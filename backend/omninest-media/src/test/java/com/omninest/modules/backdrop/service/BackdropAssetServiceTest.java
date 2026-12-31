package com.omninest.modules.backdrop.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.modules.media.support.TestTempStagingPort;
import com.omninest.common.concurrency.DistributedLock;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.modules.backdrop.config.BackdropRuntimeConfigService;
import com.omninest.modules.backdrop.domain.BackdropAsset;
import com.omninest.modules.backdrop.domain.BackdropAssetStatus;
import com.omninest.modules.backdrop.dto.BackdropDtos.BackdropAssetDto;
import com.omninest.modules.backdrop.repository.BackdropAssetRepository;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileIngressStagingService;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.quota.service.StorageQuotaService;
import com.omninest.modules.video.service.WebpThumbnailEncoder;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.TransactionStatus;
import org.springframework.transaction.support.SimpleTransactionStatus;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionSynchronizationUtils;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 背景素材应用服务测试。
 *
 * @author OmniNest
 */
class BackdropAssetServiceTest {
    private static final UUID OWNER_ID = UUID.fromString("11111111-1111-1111-1111-111111111111");

    private BackdropAssetRepository backdropAssetRepository;
    private BackdropRuntimeConfigService runtimeConfigService;
    private DerivedAssetStorageService derivedAssetStorageService;
    private FileQueryService fileQueryService;
    private StorageQuotaService storageQuotaService;
    private FileIngressStagingService ingressStagingService;
    private BackdropScanTaskService backdropScanTaskService;
    private RateLimitService rateLimitService;
    private BackdropVideoThumbnailExtractor videoThumbnailExtractor;
    private BackdropAssetService service;
    private final AtomicReference<BackdropAsset> storedAsset = new AtomicReference<>();

    @BeforeEach
    void setUp() {
        backdropAssetRepository = mock(BackdropAssetRepository.class);
        runtimeConfigService = mock(BackdropRuntimeConfigService.class);
        derivedAssetStorageService = mock(DerivedAssetStorageService.class);
        fileQueryService = mock(FileQueryService.class);
        storageQuotaService = mock(StorageQuotaService.class);
        ingressStagingService = mock(FileIngressStagingService.class);
        backdropScanTaskService = mock(BackdropScanTaskService.class);
        rateLimitService = mock(RateLimitService.class);
        videoThumbnailExtractor = mock(BackdropVideoThumbnailExtractor.class);
        when(videoThumbnailExtractor.extractFirstFrame(any(), any()))
                .thenReturn(Optional.empty());

        when(runtimeConfigService.uploadRatePerHour()).thenReturn(20);
        when(runtimeConfigService.maxAssetsPerUser()).thenReturn(30);
        when(runtimeConfigService.maxImageBytes()).thenReturn(20L * 1024 * 1024);
        when(runtimeConfigService.maxVideoBytes()).thenReturn(64L * 1024 * 1024);
        when(rateLimitService.tryAcquire(anyString(), anyInt(), any(Duration.class))).thenReturn(true);
        when(backdropAssetRepository.save(any())).thenAnswer(invocation -> {
            storedAsset.set(invocation.getArgument(0));
            return invocation.getArgument(0);
        });
        when(backdropAssetRepository.countByOwnerUserIdAndStatusNot(any(), any())).thenReturn(0L);
        when(fileQueryService.createDownloadUrlAs(any(), any())).thenAnswer(invocation -> new FileDownloadUrlDto(
                invocation.getArgument(1), "file", "https://signed/" + invocation.getArgument(1),
                Instant.now().plusSeconds(900)));

        service = newService(afterCommitFiringTransactionManager());
    }

    /**
     * 以指定事务管理器装配被测服务，其余协作者复用同一组 mock。
     */
    private BackdropAssetService newService(PlatformTransactionManager manager) {
        return new BackdropAssetService(
                backdropAssetRepository,
                runtimeConfigService,
                derivedAssetStorageService,
                fileQueryService,
                storageQuotaService,
                ingressStagingService,
                backdropScanTaskService,
                rateLimitService,
                videoThumbnailExtractor,
                new TestTempStagingPort(),
                manager
        );
    }

    /**
     * 迷你事务管理器:注册同步器并在 commit 时触发 afterCommit,模拟真实提交语义。
     */
    private PlatformTransactionManager afterCommitFiringTransactionManager() {
        return new PlatformTransactionManager() {
            @Override
            public TransactionStatus getTransaction(TransactionDefinition definition) {
                if (!TransactionSynchronizationManager.isSynchronizationActive()) {
                    TransactionSynchronizationManager.initSynchronization();
                }
                return new SimpleTransactionStatus();
            }

            @Override
            public void commit(TransactionStatus status) {
                try {
                    TransactionSynchronizationUtils.triggerAfterCommit();
                } finally {
                    if (TransactionSynchronizationManager.isSynchronizationActive()) {
                        TransactionSynchronizationManager.clearSynchronization();
                    }
                }
            }

            @Override
            public void rollback(TransactionStatus status) {
                if (TransactionSynchronizationManager.isSynchronizationActive()) {
                    TransactionSynchronizationManager.clearSynchronization();
                }
            }
        };
    }

    @Test
    void uploadImageStagesAndDispatchesSecurityScan() throws IOException {
        stubFreshInsert();
        UUID ingressItemId = UUID.randomUUID();
        UUID scanTaskId = UUID.randomUUID();
        when(ingressStagingService.stage(any(), anyString(), any(UUID.class), anyString(), anyString(),
                any(java.nio.file.Path.class))).thenReturn(ingressItemId);
        when(backdropScanTaskService.enqueueScanTask(any(), any(UUID.class), any(UUID.class), anyString()))
                .thenReturn(scanTaskId);

        BackdropAssetDto dto = service.uploadAsset(OWNER_ID, pngUpload());

        assertThat(storedAsset.get().getStatus()).isEqualTo(BackdropAssetStatus.PROCESSING);
        assertThat(storedAsset.get().getFileNodeId()).isNull();
        assertThat(dto.status()).isEqualTo("PROCESSING");
        verify(storageQuotaService).reserve(eq(OWNER_ID), eq("BACKDROP_UPLOAD"), any(UUID.class),
                anyLong(), any(Instant.class));
        verify(storageQuotaService).extendReservation(eq("BACKDROP_UPLOAD"), any(UUID.class), any(Instant.class));
        verify(backdropScanTaskService).enqueueScanTask(eq(OWNER_ID), any(UUID.class), eq(ingressItemId), anyString());
        verify(derivedAssetStorageService, never()).store(any(), anyString(), any(), anyString(), anyString(),
                anyString(), any(java.nio.file.Path.class));
        verify(ingressStagingService, never()).markAvailable(any(), any());
        verify(ingressStagingService, never()).markAvailableWithinTransaction(any(), any());
    }

    @Test
    void duplicateReadyAssetReturnsExistingWithoutRestoring() throws IOException {
        BackdropAsset existing = readyAsset();
        when(backdropAssetRepository.findByOwnerUserIdAndSha256(any(), any()))
                .thenReturn(Optional.of(existing));

        BackdropAssetDto dto = service.uploadAsset(OWNER_ID, pngUpload());

        assertThat(dto.id()).isEqualTo(existing.getId());
        verify(derivedAssetStorageService, never()).store(any(), anyString(), any(), anyString(), anyString(),
                anyString(), any(java.nio.file.Path.class));
        verify(storageQuotaService, never()).reserve(any(), anyString(), any(), anyLong(), any(Instant.class));
        verify(ingressStagingService, never()).stage(any(), anyString(), any(), anyString(), anyString(),
                any(java.nio.file.Path.class));
    }

    @Test
    void duplicateFailedAssetIsRestagedForSecurityScan() throws IOException {
        BackdropAsset failed = readyAsset();
        failed.setStatus(BackdropAssetStatus.FAILED);
        failed.setFailReason("原始对象缺失，对账标记");
        UUID oldNodeId = failed.getFileNodeId();
        UUID ingressItemId = UUID.randomUUID();
        when(backdropAssetRepository.findByOwnerUserIdAndSha256(any(), any()))
                .thenReturn(Optional.of(failed));
        when(ingressStagingService.stage(any(), anyString(), any(UUID.class), anyString(), anyString(),
                any(java.nio.file.Path.class))).thenReturn(ingressItemId);
        when(backdropScanTaskService.enqueueScanTask(any(), any(UUID.class), any(UUID.class), anyString()))
                .thenReturn(UUID.randomUUID());

        BackdropAssetDto dto = service.uploadAsset(OWNER_ID, pngUpload());

        verify(derivedAssetStorageService).deleteOwned(OWNER_ID, oldNodeId);
        assertThat(failed.getStatus()).isEqualTo(BackdropAssetStatus.PROCESSING);
        assertThat(failed.getFailReason()).isNull();
        assertThat(failed.getFileNodeId()).isNull();
        assertThat(dto.status()).isEqualTo("PROCESSING");
    }

    @Test
    void countLimitExceededFailsFastBeforeReservation() throws IOException {
        when(backdropAssetRepository.countByOwnerUserIdAndStatusNot(any(), any())).thenReturn(30L);

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID, pngUpload()))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode().getCode()).isEqualTo(8003));

        verify(storageQuotaService, never()).reserve(any(), anyString(), any(), anyLong(), any(Instant.class));
        verify(storageQuotaService, never()).releaseReservation(anyString(), any());
        verify(derivedAssetStorageService, never()).store(any(), anyString(), any(), anyString(), anyString(),
                anyString(), any(java.nio.file.Path.class));
    }

    @Test
    void stageFailureDoesNotCreateRowOrReservation() throws IOException {
        stubFreshInsert();
        when(ingressStagingService.stage(any(), anyString(), any(UUID.class), anyString(), anyString(),
                any(java.nio.file.Path.class)))
                .thenThrow(new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "派生资源保存失败"));

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID, pngUpload()))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode().getCode()).isEqualTo(4001));

        // 暂存对象存储已前置到分布式锁与事务之外，暂存失败不会落库也不会预留配额。
        verify(storageQuotaService, never()).reserve(any(), anyString(), any(), anyLong(), any(Instant.class));
        verify(backdropAssetRepository, never()).save(any());
        verify(backdropScanTaskService, never()).enqueueScanTask(any(), any(), any(), anyString());
    }

    @Test
    void unknownMagicIsRejected() {
        byte[] garbage = new byte[1024];
        garbage[0] = 0x00;
        garbage[1] = 0x11;

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID,
                        new MockMultipartFile("file", "wallpaper.png", "image/png", garbage)))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode().getCode()).isEqualTo(8002));
    }

    @Test
    void oversizedVideoIsRejected() {
        byte[] bigVideo = new byte[128 * 1024 * 1024];
        bigVideo[4] = 'f';
        bigVideo[5] = 't';
        bigVideo[6] = 'y';
        bigVideo[7] = 'p';
        bigVideo[8] = 'i';
        bigVideo[9] = 's';
        bigVideo[10] = 'o';
        bigVideo[11] = 'm';
        when(runtimeConfigService.maxVideoBytes()).thenReturn(1024L * 1024);

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID,
                        new MockMultipartFile("file", "clip.mp4", "video/mp4", bigVideo)))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode().getCode()).isEqualTo(8004));
    }

    @Test
    void extensionMagicMismatchIsRejected() {
        byte[] fakePng = new byte[1024];
        fakePng[0] = (byte) 0x89;
        fakePng[1] = 0x50;
        fakePng[2] = 0x4E;
        fakePng[3] = 0x47;

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID,
                        new MockMultipartFile("file", "clip.mp4", "video/mp4", fakePng)))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode().getCode()).isEqualTo(8002));
    }

    @Test
    void rateLimitedUploadIsRejected() throws IOException {
        when(rateLimitService.tryAcquire(anyString(), anyInt(), any(Duration.class))).thenReturn(false);

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID, pngUpload()))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode().getCode()).isEqualTo(429));
        verify(derivedAssetStorageService, never()).store(any(), anyString(), any(), anyString(), anyString(),
                anyString(), any(java.nio.file.Path.class));
        verify(ingressStagingService, never()).stage(any(), anyString(), any(), anyString(), anyString(),
                any(java.nio.file.Path.class));
    }

    @Test
    void deleteReadyAssetReleasesQuotaAndCleansDerivedAfterCommit() {
        BackdropAsset asset = readyAsset();
        when(backdropAssetRepository.findByIdAndOwnerUserId(asset.getId(), OWNER_ID))
                .thenReturn(Optional.of(asset));
        when(storageQuotaService.settledBytes("BACKDROP_UPLOAD", asset.getId()))
                .thenReturn(asset.getFileSize());

        service.deleteAsset(OWNER_ID, asset.getId());

        verify(backdropAssetRepository).delete(asset);
        verify(storageQuotaService).decrementUsage(OWNER_ID, asset.getFileSize());
        verify(storageQuotaService, never()).releaseReservation(anyString(), any());
        verify(derivedAssetStorageService).deleteOwned(OWNER_ID, asset.getFileNodeId());
        verify(derivedAssetStorageService).deleteOwned(OWNER_ID, asset.getThumbFileId());
    }

    @Test
    void deleteFailedAssetWithoutSettledUsageKeepsQuotaLedgerUntouched() {
        BackdropAsset asset = readyAsset();
        asset.setStatus(BackdropAssetStatus.FAILED);
        when(backdropAssetRepository.findByIdAndOwnerUserId(asset.getId(), OWNER_ID))
                .thenReturn(Optional.of(asset));
        // 扫描失败时预留已按 0 结算，used_bytes 从未加计，删除不能再扣。
        when(storageQuotaService.settledBytes("BACKDROP_UPLOAD", asset.getId())).thenReturn(0L);

        service.deleteAsset(OWNER_ID, asset.getId());

        verify(storageQuotaService, never()).decrementUsage(any(), anyLong());
        verify(storageQuotaService, never()).releaseReservation(anyString(), any());
    }

    @Test
    void deleteProcessingAssetReleasesReservationInsteadOfUsage() {
        BackdropAsset asset = readyAsset();
        asset.setStatus(BackdropAssetStatus.PROCESSING);
        when(backdropAssetRepository.findByIdAndOwnerUserId(asset.getId(), OWNER_ID))
                .thenReturn(Optional.of(asset));

        service.deleteAsset(OWNER_ID, asset.getId());

        verify(storageQuotaService).releaseReservation("BACKDROP_UPLOAD", asset.getId());
        verify(storageQuotaService, never()).decrementUsage(any(), anyLong());
    }

    @Test
    void deleteForeignOrMissingAssetReturnsNotFound() {
        when(backdropAssetRepository.findByIdAndOwnerUserId(any(), any())).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.deleteAsset(OWNER_ID, UUID.randomUUID()))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode().getCode()).isEqualTo(8001));
    }

    @Test
    void deleteAllAssetsRemovesEveryOwnedAsset() {
        BackdropAsset first = readyAsset();
        BackdropAsset second = readyAsset();
        when(backdropAssetRepository.findByOwnerUserIdOrderByUpdatedAtDesc(OWNER_ID))
                .thenReturn(List.of(first, second));
        when(backdropAssetRepository.findByIdAndOwnerUserId(first.getId(), OWNER_ID))
                .thenReturn(Optional.of(first));
        when(backdropAssetRepository.findByIdAndOwnerUserId(second.getId(), OWNER_ID))
                .thenReturn(Optional.of(second));
        when(storageQuotaService.settledBytes(anyString(), any())).thenReturn(1024L);

        BackdropAssetService.DeleteAllResult result = service.deleteAllAssets(OWNER_ID);

        assertThat(result.deleted()).isEqualTo(2);
        assertThat(result.failed()).isZero();
        verify(backdropAssetRepository).delete(first);
        verify(backdropAssetRepository).delete(second);
        verify(storageQuotaService, org.mockito.Mockito.times(2))
                .decrementUsage(eq(OWNER_ID), anyLong());
    }

    @Test
    void completeStagedAssetPublishesAndMarksAvailable() throws IOException {
        BackdropAsset processing = readyAsset();
        processing.setStatus(BackdropAssetStatus.PROCESSING);
        processing.setFileNodeId(null);
        processing.setThumbFileId(null);
        UUID ingressItemId = UUID.randomUUID();
        UUID publishedNodeId = UUID.randomUUID();
        UUID thumbFileId = UUID.randomUUID();
        java.nio.file.Path tempFile = java.nio.file.Files.createTempFile("staged-test", ".png");
        java.nio.file.Files.write(tempFile, pngBytes());
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(backdropAssetRepository.findById(processing.getId()))
                .thenReturn(Optional.of(processing));
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), anyString(), eq(processing.getId()), anyString(), anyString(), anyString(),
                any(java.nio.file.Path.class)))
                .thenReturn(publishedNodeId, thumbFileId);

        service.completeStagedAsset(OWNER_ID, processing.getId(), ingressItemId, "original.png");

        assertThat(processing.getStatus()).isEqualTo(BackdropAssetStatus.READY);
        assertThat(processing.getFileNodeId()).isEqualTo(publishedNodeId);
        assertThat(processing.getThumbFileId()).isEqualTo(thumbFileId);
        verify(storageQuotaService).settleReservation("BACKDROP_UPLOAD", processing.getId(), 1024L);
        verify(ingressStagingService).markAvailableWithinTransaction(ingressItemId, publishedNodeId);
        verify(derivedAssetStorageService, never()).deleteOwned(any(), any());
    }

    @Test
    void completeStagedAssetFailureMarksFailedAndReleasesReservation() throws IOException {
        BackdropAsset processing = readyAsset();
        processing.setStatus(BackdropAssetStatus.PROCESSING);
        processing.setFileNodeId(null);
        UUID ingressItemId = UUID.randomUUID();
        java.nio.file.Path tempFile = java.nio.file.Files.createTempFile("staged-test", ".png");
        java.nio.file.Files.write(tempFile, pngBytes());
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(backdropAssetRepository.findById(processing.getId()))
                .thenReturn(Optional.of(processing));
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), anyString(), eq(processing.getId()), anyString(), anyString(), anyString(),
                any(java.nio.file.Path.class)))
                .thenThrow(new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "派生资源保存失败"));

        assertThatThrownBy(() -> service.completeStagedAsset(
                OWNER_ID, processing.getId(), ingressItemId, "original.png"))
                .isInstanceOf(BusinessException.class);

        // 瞬态失败保持 PROCESSING 等待 MQ 退避重试，不能首败即写 FAILED 破坏重试收敛；终态失败由死信收敛统一释放预留。
        assertThat(processing.getStatus()).isEqualTo(BackdropAssetStatus.PROCESSING);
        assertThat(processing.getFileNodeId()).isNull();
        verify(storageQuotaService, never()).releaseReservation("BACKDROP_UPLOAD", processing.getId());
        verify(ingressStagingService, never()).markAvailable(any(), any());
        verify(ingressStagingService, never()).markAvailableWithinTransaction(any(), any());
    }

    @Test
    void duplicateFailedAssetReuseReservesQuotaForExistingAssetId() throws IOException {
        BackdropAsset failed = readyAsset();
        failed.setStatus(BackdropAssetStatus.FAILED);
        failed.setFailReason("原始对象缺失，对账标记");
        when(backdropAssetRepository.findByOwnerUserIdAndSha256(any(), any()))
                .thenReturn(Optional.of(failed));
        when(ingressStagingService.stage(any(), anyString(), any(UUID.class), anyString(), anyString(),
                any(java.nio.file.Path.class))).thenReturn(UUID.randomUUID());
        when(backdropScanTaskService.enqueueScanTask(any(), any(UUID.class), any(UUID.class), anyString()))
                .thenReturn(UUID.randomUUID());

        BackdropAssetDto dto = service.uploadAsset(OWNER_ID, pngUpload());

        // 去重复活与全新上传同口径：必须按既有 assetId 预留配额，否则结算空转、字节不计账。
        assertThat(dto.status()).isEqualTo("PROCESSING");
        verify(storageQuotaService).reserve(eq(OWNER_ID), eq("BACKDROP_UPLOAD"), eq(failed.getId()),
                anyLong(), any(Instant.class));
        verify(storageQuotaService).extendReservation(eq("BACKDROP_UPLOAD"), eq(failed.getId()),
                any(Instant.class));
    }

    @Test
    void duplicateFailedAssetReuseEnforcesCountLimitBeforeRestaging() throws IOException {
        BackdropAsset failed = readyAsset();
        failed.setStatus(BackdropAssetStatus.FAILED);
        when(backdropAssetRepository.findByOwnerUserIdAndSha256(any(), any()))
                .thenReturn(Optional.of(failed));
        when(backdropAssetRepository.countByOwnerUserIdAndStatusNot(any(), any())).thenReturn(30L);

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID, pngUpload()))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode().getCode()).isEqualTo(8003));

        verify(storageQuotaService, never()).reserve(any(), anyString(), any(), anyLong(), any(Instant.class));
        verify(ingressStagingService, never()).stage(any(), anyString(), any(), anyString(), anyString(),
                any(java.nio.file.Path.class));
        verify(derivedAssetStorageService, never()).deleteOwned(any(), any());
        assertThat(failed.getStatus()).isEqualTo(BackdropAssetStatus.FAILED);
    }

    @Test
    void completeStagedAssetCleansImageThumbnailTempFile() throws IOException {
        BackdropAsset processing = readyAsset();
        processing.setStatus(BackdropAssetStatus.PROCESSING);
        processing.setFileNodeId(null);
        processing.setThumbFileId(null);
        UUID ingressItemId = UUID.randomUUID();
        java.nio.file.Path tempFile = java.nio.file.Files.createTempFile("staged-test", ".png");
        java.nio.file.Files.write(tempFile, pngBytes());
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(backdropAssetRepository.findById(processing.getId()))
                .thenReturn(Optional.of(processing));
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), anyString(), eq(processing.getId()), anyString(), anyString(), anyString(),
                any(java.nio.file.Path.class)))
                .thenReturn(UUID.randomUUID(), UUID.randomUUID());

        service.completeStagedAsset(OWNER_ID, processing.getId(), ingressItemId, "original.png");

        ArgumentCaptor<Path> pathCaptor = ArgumentCaptor.forClass(Path.class);
        verify(derivedAssetStorageService, Mockito.times(2)).store(
                eq(OWNER_ID), anyString(), eq(processing.getId()), anyString(), anyString(), anyString(),
                pathCaptor.capture());
        // 第二次存储为图片缩略图：backdrop-thumb-* 临时文件必须在存储后删除。
        Path thumbnailPath = pathCaptor.getAllValues().get(1);
        assertThat(thumbnailPath.getFileName().toString()).startsWith("backdrop-thumb-");
        assertThat(Files.exists(thumbnailPath)).isFalse();
    }

    @Test
    void completeStagedWebpAssetDecodesViaPureJavaReaderAndPublishesThumbnail() throws IOException {
        BackdropAsset processing = readyAsset();
        processing.setStatus(BackdropAssetStatus.PROCESSING);
        processing.setFileNodeId(null);
        processing.setThumbFileId(null);
        UUID ingressItemId = UUID.randomUUID();
        UUID publishedNodeId = UUID.randomUUID();
        UUID thumbFileId = UUID.randomUUID();
        byte[] minimalWebp = Base64.getDecoder().decode(
                "UklGRiQAAABXRUJQVlA4IBgAAAAwAQCdASoBAAEAAwA0JaQAA3AA/vuUAAA=");
        Path tempFile = Files.createTempFile("staged-webp-test", ".webp");
        Files.write(tempFile, minimalWebp);
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(backdropAssetRepository.findById(processing.getId()))
                .thenReturn(Optional.of(processing));
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), anyString(), eq(processing.getId()), anyString(), anyString(), anyString(),
                any(Path.class)))
                .thenReturn(publishedNodeId, thumbFileId);

        service.completeStagedAsset(OWNER_ID, processing.getId(), ingressItemId, "original.webp");

        assertThat(processing.getStatus()).isEqualTo(BackdropAssetStatus.READY);
        assertThat(processing.getWidth()).isEqualTo(1);
        assertThat(processing.getHeight()).isEqualTo(1);
        assertThat(processing.getThumbFileId()).isEqualTo(thumbFileId);
    }

    @Test
    void completeStagedAssetUsesWebpSubprocessEncoderWhenAvailableAndCleansTempFiles() throws IOException {
        WebpThumbnailEncoder webpEncoder = mock(WebpThumbnailEncoder.class);
        when(webpEncoder.isAvailable()).thenReturn(true);
        AtomicReference<Path> intermediatePng = new AtomicReference<>();
        AtomicReference<Path> webpOutput = new AtomicReference<>();
        when(webpEncoder.encode(any(Path.class), any(Path.class), eq(82))).thenAnswer(invocation -> {
            Path png = invocation.getArgument(0);
            Path out = invocation.getArgument(1);
            intermediatePng.set(png);
            webpOutput.set(out);
            assertThat(png).exists();
            assertThat(Files.size(png)).isPositive();
            Files.write(out, new byte[]{'R', 'I', 'F', 'F', 1, 2, 3, 4});
            return true;
        });
        BackdropAssetService webpService = new BackdropAssetService(
                backdropAssetRepository,
                runtimeConfigService,
                derivedAssetStorageService,
                fileQueryService,
                storageQuotaService,
                ingressStagingService,
                backdropScanTaskService,
                rateLimitService,
                videoThumbnailExtractor,
                new TestTempStagingPort(),
                afterCommitFiringTransactionManager(),
                webpEncoder
        );
        BackdropAsset processing = readyAsset();
        processing.setStatus(BackdropAssetStatus.PROCESSING);
        processing.setFileNodeId(null);
        processing.setThumbFileId(null);
        UUID ingressItemId = UUID.randomUUID();
        UUID publishedNodeId = UUID.randomUUID();
        UUID thumbFileId = UUID.randomUUID();
        Path tempFile = Files.createTempFile("staged-webp-encode-", ".png");
        Files.write(tempFile, pngBytes());
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(backdropAssetRepository.findById(processing.getId()))
                .thenReturn(Optional.of(processing));
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), eq("BACKDROP"), eq(processing.getId()), eq("ORIGINAL"),
                eq("original.png"), eq("image/png"), any(Path.class)))
                .thenReturn(publishedNodeId);
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), eq("BACKDROP"), eq(processing.getId()), eq("THUMBNAIL"),
                eq("thumbnail.webp"), eq("image/webp"), any(Path.class)))
                .thenReturn(thumbFileId);

        webpService.completeStagedAsset(OWNER_ID, processing.getId(), ingressItemId, "original.png");

        assertThat(processing.getStatus()).isEqualTo(BackdropAssetStatus.READY);
        assertThat(processing.getThumbFileId()).isEqualTo(thumbFileId);
        assertThat(intermediatePng.get()).doesNotExist();
        assertThat(webpOutput.get()).doesNotExist();
        verify(derivedAssetStorageService).store(
                eq(OWNER_ID), eq("BACKDROP"), eq(processing.getId()), eq("THUMBNAIL"),
                eq("thumbnail.webp"), eq("image/webp"), any(Path.class));
    }

    @Test
    void completeStagedAssetFallsBackToJpegWhenWebpSubprocessFails() throws IOException {
        WebpThumbnailEncoder webpEncoder = mock(WebpThumbnailEncoder.class);
        when(webpEncoder.isAvailable()).thenReturn(true);
        when(webpEncoder.encode(any(Path.class), any(Path.class), eq(82))).thenReturn(false);
        BackdropAssetService webpService = new BackdropAssetService(
                backdropAssetRepository,
                runtimeConfigService,
                derivedAssetStorageService,
                fileQueryService,
                storageQuotaService,
                ingressStagingService,
                backdropScanTaskService,
                rateLimitService,
                videoThumbnailExtractor,
                new TestTempStagingPort(),
                afterCommitFiringTransactionManager(),
                webpEncoder
        );
        BackdropAsset processing = readyAsset();
        processing.setStatus(BackdropAssetStatus.PROCESSING);
        processing.setFileNodeId(null);
        processing.setThumbFileId(null);
        UUID ingressItemId = UUID.randomUUID();
        UUID publishedNodeId = UUID.randomUUID();
        UUID thumbFileId = UUID.randomUUID();
        Path tempFile = Files.createTempFile("staged-webp-fallback-", ".png");
        Files.write(tempFile, pngBytes());
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(backdropAssetRepository.findById(processing.getId()))
                .thenReturn(Optional.of(processing));
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), eq("BACKDROP"), eq(processing.getId()), eq("ORIGINAL"),
                eq("original.png"), eq("image/png"), any(Path.class)))
                .thenReturn(publishedNodeId);
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), eq("BACKDROP"), eq(processing.getId()), eq("THUMBNAIL"),
                eq("thumbnail.jpg"), eq("image/jpeg"), any(Path.class)))
                .thenReturn(thumbFileId);

        webpService.completeStagedAsset(OWNER_ID, processing.getId(), ingressItemId, "original.png");

        assertThat(processing.getStatus()).isEqualTo(BackdropAssetStatus.READY);
        assertThat(processing.getThumbFileId()).isEqualTo(thumbFileId);
        verify(derivedAssetStorageService).store(
                eq(OWNER_ID), eq("BACKDROP"), eq(processing.getId()), eq("THUMBNAIL"),
                eq("thumbnail.jpg"), eq("image/jpeg"), any(Path.class));
    }

    @Test
    void publishTransactionMemberFailureRollsBackReadyWriteAndMarksFailed() throws IOException {
        BackdropAsset processing = readyAsset();
        processing.setStatus(BackdropAssetStatus.PROCESSING);
        processing.setFileNodeId(null);
        processing.setThumbFileId(null);
        UUID ingressItemId = UUID.randomUUID();
        UUID publishedNodeId = UUID.randomUUID();
        UUID thumbFileId = UUID.randomUUID();
        Path tempFile = Files.createTempFile("staged-test", ".png");
        Files.write(tempFile, pngBytes());
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), anyString(), eq(processing.getId()), anyString(), anyString(), anyString(),
                any(Path.class)))
                .thenReturn(publishedNodeId, thumbFileId);

        // 模拟真实数据库事务语义：findById 每次返回游离副本，事务内 save 只暂存，
        // 提交才落行、回滚整体丢弃；任何一步移出事务都会被下方布尔位抓到。
        AtomicBoolean insidePublishTransaction = new AtomicBoolean(false);
        AtomicBoolean readySaveInsideTransaction = new AtomicBoolean(false);
        AtomicBoolean settleInsideTransaction = new AtomicBoolean(false);
        AtomicBoolean markAvailableInsideTransaction = new AtomicBoolean(false);
        AtomicReference<BackdropAsset> committedRow = new AtomicReference<>(detachedCopy(processing));
        AtomicReference<BackdropAsset> stagedSave = new AtomicReference<>();
        PlatformTransactionManager recordingManager = new PlatformTransactionManager() {
            @Override
            public TransactionStatus getTransaction(TransactionDefinition definition) {
                if (!TransactionSynchronizationManager.isSynchronizationActive()) {
                    TransactionSynchronizationManager.initSynchronization();
                }
                stagedSave.set(null);
                insidePublishTransaction.set(true);
                return new SimpleTransactionStatus();
            }

            @Override
            public void commit(TransactionStatus status) {
                insidePublishTransaction.set(false);
                BackdropAsset pending = stagedSave.getAndSet(null);
                if (pending != null) {
                    committedRow.set(pending);
                }
                if (TransactionSynchronizationManager.isSynchronizationActive()) {
                    TransactionSynchronizationUtils.triggerAfterCommit();
                    TransactionSynchronizationManager.clearSynchronization();
                }
            }

            @Override
            public void rollback(TransactionStatus status) {
                insidePublishTransaction.set(false);
                stagedSave.set(null);
                if (TransactionSynchronizationManager.isSynchronizationActive()) {
                    TransactionSynchronizationManager.clearSynchronization();
                }
            }
        };
        BackdropAssetService transactionalService = newService(recordingManager);

        when(backdropAssetRepository.findById(processing.getId()))
                .thenAnswer(invocation -> Optional.of(detachedCopy(committedRow.get())));
        when(backdropAssetRepository.save(any(BackdropAsset.class))).thenAnswer(invocation -> {
            BackdropAsset candidate = invocation.getArgument(0);
            if (insidePublishTransaction.get()) {
                stagedSave.set(detachedCopy(candidate));
                if (candidate.getStatus() == BackdropAssetStatus.READY) {
                    readySaveInsideTransaction.set(true);
                }
            } else {
                committedRow.set(detachedCopy(candidate));
            }
            return candidate;
        });
        Mockito.doAnswer(invocation -> {
            settleInsideTransaction.set(insidePublishTransaction.get());
            return null;
        }).when(storageQuotaService).settleReservation(anyString(), any(UUID.class), anyLong());
        Mockito.doAnswer(invocation -> {
            markAvailableInsideTransaction.set(insidePublishTransaction.get());
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "入库记录标记可用失败");
        }).when(ingressStagingService).markAvailableWithinTransaction(any(UUID.class), any(UUID.class));

        assertThatThrownBy(() -> transactionalService.completeStagedAsset(
                OWNER_ID, processing.getId(), ingressItemId, "original.png"))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode().getCode()).isEqualTo(4001));

        // READY 写入、配额结算与入库记录置可用必须同处一个事务回调内。
        assertThat(readySaveInsideTransaction).isTrue();
        assertThat(settleInsideTransaction).isTrue();
        assertThat(markAvailableInsideTransaction).isTrue();
        // 事务回滚后 READY 写入未落库，保持 PROCESSING 允许后续重试，同时立即回收本次落盘的派生对象。
        assertThat(committedRow.get().getStatus()).isEqualTo(BackdropAssetStatus.PROCESSING);
        assertThat(committedRow.get().getFileNodeId()).isNull();
        assertThat(committedRow.get().getThumbFileId()).isNull();
        verify(storageQuotaService, never()).releaseReservation("BACKDROP_UPLOAD", processing.getId());
        // 本次已落库的原始与缩略图对象必须显式回收。
        verify(derivedAssetStorageService).deleteOwned(OWNER_ID, publishedNodeId);
        verify(derivedAssetStorageService).deleteOwned(OWNER_ID, thumbFileId);
        verify(ingressStagingService, never()).releaseObject(any(UUID.class));
    }

    @Test
    void rejectsHeicFtypDisguisedAsMp4() {
        byte[] heicHead = new byte[]{
                0x00, 0x00, 0x00, 0x18,
                'f', 't', 'y', 'p',
                'h', 'e', 'i', 'c',
                0x00, 0x00, 0x00, 0x00
        };
        MockMultipartFile file = new MockMultipartFile("file", "photo.mp4", "video/mp4", heicHead);

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID, file))
                .isInstanceOfSatisfying(BusinessException.class,
                        ex -> assertThat(ex.errorCode()).isEqualTo(ErrorCode.BACKDROP_UNSUPPORTED_FORMAT));
    }

    @Test
    void uploadRespectsPerUserDistributedLock() throws IOException {
        DistributedLock lock = mock(DistributedLock.class);
        when(lock.newToken()).thenReturn("lock-token");
        when(lock.tryLock(anyString(), eq("lock-token"), any(Duration.class))).thenReturn(false);
        BackdropAssetService lockedService = new BackdropAssetService(
                backdropAssetRepository,
                runtimeConfigService,
                derivedAssetStorageService,
                fileQueryService,
                storageQuotaService,
                ingressStagingService,
                backdropScanTaskService,
                rateLimitService,
                videoThumbnailExtractor,
                new TestTempStagingPort(),
                afterCommitFiringTransactionManager(),
                null,
                lock
        );

        assertThatThrownBy(() -> lockedService.uploadAsset(OWNER_ID, pngUpload()))
                .isInstanceOfSatisfying(BusinessException.class,
                        ex -> assertThat(ex.errorCode()).isEqualTo(ErrorCode.RATE_LIMITED));
        verify(backdropAssetRepository, never()).save(any());
    }

    @Test
    void deleteProcessingAssetCancelsActiveScanTasksAndReleasesReservation() {
        BackdropAsset processing = readyAsset();
        processing.setStatus(BackdropAssetStatus.PROCESSING);
        when(backdropAssetRepository.findByIdAndOwnerUserId(processing.getId(), OWNER_ID))
                .thenReturn(Optional.of(processing));

        service.deleteAsset(OWNER_ID, processing.getId());

        verify(backdropScanTaskService).cancelActiveScanTasks(OWNER_ID, processing.getId());
        verify(storageQuotaService).releaseReservation("BACKDROP_UPLOAD", processing.getId());
    }

    @Test
    void compensateFailedUploadStillDeletesRowWhenStorageReleaseThrows() throws IOException {
        stubFreshInsert();
        UUID ingressItemId = UUID.randomUUID();
        when(ingressStagingService.stage(any(), anyString(), any(UUID.class), anyString(), anyString(),
                any(Path.class))).thenReturn(ingressItemId);
        when(backdropScanTaskService.enqueueScanTask(any(), any(UUID.class), any(UUID.class), anyString()))
                .thenThrow(new IllegalStateException("queue unavailable"));
        Mockito.doThrow(new IllegalStateException("minio unavailable"))
                .when(ingressStagingService).releaseObject(ingressItemId);

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID, pngUpload()))
                .isInstanceOfSatisfying(BusinessException.class,
                        ex -> assertThat(ex.errorCode()).isEqualTo(ErrorCode.FILE_UPLOAD_FAILED));

        verify(backdropAssetRepository).delete(storedAsset.get());
        verify(storageQuotaService).releaseReservation("BACKDROP_UPLOAD", storedAsset.get().getId());
    }

    @Test
    void resurrectingPreviouslySettledFailedAssetUsesFreshAssetIdForQuota() throws IOException {
        BackdropAsset oldFailed = readyAsset();
        oldFailed.setStatus(BackdropAssetStatus.FAILED);
        UUID oldAssetId = oldFailed.getId();
        UUID ingressItemId = UUID.randomUUID();
        when(backdropAssetRepository.findByOwnerUserIdAndSha256(eq(OWNER_ID), anyString()))
                .thenReturn(Optional.of(oldFailed));
        when(storageQuotaService.settledBytes("BACKDROP_UPLOAD", oldAssetId)).thenReturn(1024L);
        when(ingressStagingService.stage(any(), anyString(), any(UUID.class), anyString(), anyString(),
                any(Path.class))).thenReturn(ingressItemId);
        when(backdropScanTaskService.enqueueScanTask(any(), any(UUID.class), eq(ingressItemId), anyString()))
                .thenReturn(UUID.randomUUID());

        BackdropAssetDto dto = service.uploadAsset(OWNER_ID, pngUpload());

        assertThat(dto.id()).isNotEqualTo(oldAssetId);
        verify(backdropAssetRepository).delete(oldFailed);
        verify(storageQuotaService).reserve(
                eq(OWNER_ID), eq("BACKDROP_UPLOAD"), eq(dto.id()), anyLong(), any(Instant.class));
    }

    @Test
    void completeStagedAssetRefusesToOverwriteFailedAssetAndCleansDerivedNodes() throws IOException {
        BackdropAsset failed = readyAsset();
        failed.setStatus(BackdropAssetStatus.FAILED);
        failed.setFileNodeId(null);
        failed.setThumbFileId(null);
        UUID ingressItemId = UUID.randomUUID();
        UUID publishedNodeId = UUID.randomUUID();
        UUID thumbNodeId = UUID.randomUUID();
        Path tempFile = Files.createTempFile("staged-failed-test", ".png");
        Files.write(tempFile, pngBytes());
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), anyString(), eq(failed.getId()), anyString(), anyString(), anyString(),
                any(Path.class)))
                .thenReturn(publishedNodeId, thumbNodeId);
        when(backdropAssetRepository.findById(failed.getId())).thenReturn(Optional.of(failed));

        assertThatThrownBy(() -> service.completeStagedAsset(OWNER_ID, failed.getId(), ingressItemId, "original.png"))
                .isInstanceOfSatisfying(BusinessException.class,
                        ex -> assertThat(ex.errorCode()).isEqualTo(ErrorCode.BACKDROP_SCAN_FAILED));

        assertThat(failed.getStatus()).isEqualTo(BackdropAssetStatus.FAILED);
        verify(derivedAssetStorageService).deleteOwned(OWNER_ID, publishedNodeId);
        verify(derivedAssetStorageService).deleteOwned(OWNER_ID, thumbNodeId);
        verify(storageQuotaService, never()).settleReservation(anyString(), any(), anyLong());
    }

    @Test
    void copyToStagingRejectsInvalidMagicEarlyBeforeSizeLimit() {
        when(runtimeConfigService.maxImageBytes()).thenReturn(64L);
        byte[] garbage = new byte[256];
        MockMultipartFile file = new MockMultipartFile("file", "bad.jpg", "image/jpeg", garbage);

        assertThatThrownBy(() -> service.uploadAsset(OWNER_ID, file))
                .isInstanceOfSatisfying(BusinessException.class,
                        ex -> assertThat(ex.errorCode()).isEqualTo(ErrorCode.BACKDROP_UNSUPPORTED_FORMAT));
    }

    @Test
    void completeStagedAssetFailureNeverDeletesNodesReferencedByLiveReadyAsset() throws IOException {
        BackdropAsset processing = readyAsset();
        processing.setStatus(BackdropAssetStatus.PROCESSING);
        processing.setFileNodeId(null);
        processing.setThumbFileId(null);
        UUID ingressItemId = UUID.randomUUID();
        UUID sharedOriginalId = UUID.randomUUID();
        UUID sharedThumbId = UUID.randomUUID();
        Path tempFile = Files.createTempFile("staged-concurrent-ready-", ".png");
        Files.write(tempFile, pngBytes());
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), anyString(), eq(processing.getId()), anyString(), anyString(), anyString(),
                any(Path.class)))
                .thenReturn(sharedOriginalId, sharedThumbId);

        // 模拟并发 Worker 1 先一步将同一确定性节点提交为 READY，Worker 2 的 save 抛乐观锁冲突。
        BackdropAsset liveReady = detachedCopy(processing);
        liveReady.setStatus(BackdropAssetStatus.READY);
        liveReady.setFileNodeId(sharedOriginalId);
        liveReady.setThumbFileId(sharedThumbId);
        when(backdropAssetRepository.findById(processing.getId()))
                .thenReturn(Optional.of(processing), Optional.of(liveReady));
        when(backdropAssetRepository.save(any(BackdropAsset.class)))
                .thenThrow(new OptimisticLockingFailureException("stale version"));

        assertThatThrownBy(() -> service.completeStagedAsset(OWNER_ID, processing.getId(), ingressItemId, "original.png"))
                .isInstanceOf(OptimisticLockingFailureException.class);

        verify(derivedAssetStorageService, never()).deleteOwned(OWNER_ID, sharedOriginalId);
        verify(derivedAssetStorageService, never()).deleteOwned(OWNER_ID, sharedThumbId);
    }

    @Test
    void completeStagedAssetShortCircuitsWhenAlreadyReadyAndCleansAlternateThumbnail() throws IOException {
        UUID sharedOriginalId = UUID.randomUUID();
        UUID liveWebpThumbId = UUID.randomUUID();
        UUID alternateJpgThumbId = UUID.randomUUID();
        BackdropAsset liveReady = readyAsset();
        liveReady.setStatus(BackdropAssetStatus.READY);
        liveReady.setFileNodeId(sharedOriginalId);
        liveReady.setThumbFileId(liveWebpThumbId);
        UUID ingressItemId = UUID.randomUUID();
        Path tempFile = Files.createTempFile("staged-already-ready-", ".png");
        Files.write(tempFile, pngBytes());
        when(ingressStagingService.copyToTempFile(ingressItemId)).thenReturn(tempFile);
        when(derivedAssetStorageService.store(
                eq(OWNER_ID), anyString(), eq(liveReady.getId()), anyString(), anyString(), anyString(),
                any(Path.class)))
                .thenReturn(sharedOriginalId, alternateJpgThumbId);
        when(backdropAssetRepository.findById(liveReady.getId())).thenReturn(Optional.of(liveReady));

        service.completeStagedAsset(OWNER_ID, liveReady.getId(), ingressItemId, "original.png");

        verify(storageQuotaService, never()).settleReservation(anyString(), any(), anyLong());
        verify(ingressStagingService, never()).markAvailableWithinTransaction(any(), any());
        verify(derivedAssetStorageService, never()).deleteOwned(OWNER_ID, sharedOriginalId);
        verify(derivedAssetStorageService).deleteOwned(OWNER_ID, alternateJpgThumbId);
        verify(ingressStagingService).markAborted(eq(ingressItemId), eq("BACKDROP_ALREADY_READY"), anyString());
        verify(ingressStagingService).releaseObject(ingressItemId);
    }

    /**
     * 生成实体的游离副本，模拟数据库读到的独立行对象。
     */
    private static BackdropAsset detachedCopy(BackdropAsset source) {
        BackdropAsset copy = new BackdropAsset();
        copy.setId(source.getId());
        copy.setOwnerUserId(source.getOwnerUserId());
        copy.setTitle(source.getTitle());
        copy.setMediaType(source.getMediaType());
        copy.setFileNodeId(source.getFileNodeId());
        copy.setPlaybackFileId(source.getPlaybackFileId());
        copy.setThumbFileId(source.getThumbFileId());
        copy.setWidth(source.getWidth());
        copy.setHeight(source.getHeight());
        copy.setDurationMs(source.getDurationMs());
        copy.setVideoCodec(source.getVideoCodec());
        copy.setFileSize(source.getFileSize());
        copy.setSha256(source.getSha256());
        copy.setStatus(source.getStatus());
        copy.setFailReason(source.getFailReason());
        copy.setVersion(source.getVersion());
        copy.setCreatedAt(source.getCreatedAt());
        copy.setUpdatedAt(source.getUpdatedAt());
        return copy;
    }

    private UUID stubFreshInsert() {
        when(backdropAssetRepository.findById(any(UUID.class))).thenAnswer(
                invocation -> Optional.ofNullable(storedAsset.get()));
        when(backdropAssetRepository.findByOwnerUserIdAndSha256(any(), any())).thenReturn(Optional.empty());
        return UUID.randomUUID();
    }

    private BackdropAsset readyAsset() {
        BackdropAsset asset = new BackdropAsset();
        asset.setId(UUID.randomUUID());
        asset.setOwnerUserId(OWNER_ID);
        asset.setTitle("mock");
        asset.setMediaType(com.omninest.modules.backdrop.domain.BackdropMediaType.IMAGE);
        asset.setFileNodeId(UUID.randomUUID());
        asset.setThumbFileId(UUID.randomUUID());
        asset.setFileSize(1024);
        asset.setSha256("mock-sha");
        asset.setStatus(BackdropAssetStatus.READY);
        asset.setCreatedAt(Instant.now());
        asset.setUpdatedAt(Instant.now());
        return asset;
    }

    private MockMultipartFile pngUpload() throws IOException {
        return new MockMultipartFile("file", "wallpaper.png", "image/png", pngBytes());
    }

    private byte[] pngBytes() throws IOException {
        java.awt.image.BufferedImage image =
                new java.awt.image.BufferedImage(8, 8, java.awt.image.BufferedImage.TYPE_INT_RGB);
        ByteArrayOutputStream output = new ByteArrayOutputStream();
        ImageIO.write(image, "png", output);
        return output.toByteArray();
    }
}
