package com.omninest.modules.music.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.doNothing;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.modules.task.domain.TaskStatus;
import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.file.service.FileDeletionService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.music.config.MusicLibraryProperties;
import com.omninest.modules.music.domain.MusicAlbum;
import com.omninest.modules.music.domain.MusicArtist;
import com.omninest.modules.music.domain.MusicScanJob;
import com.omninest.modules.music.domain.MusicTrack;
import com.omninest.modules.music.dto.MusicDtos.MusicScrapeApplyRequest;
import com.omninest.modules.music.dto.MusicDtos.MusicScrapeCandidateDto;
import com.omninest.modules.music.event.MusicScrapeEvent;
import com.omninest.modules.music.repository.MusicAlbumRepository;
import com.omninest.modules.music.repository.MusicArtistRepository;
import com.omninest.modules.music.repository.MusicFavoriteRepository;
import com.omninest.modules.music.repository.MusicPlayHistoryRepository;
import com.omninest.modules.music.repository.MusicScanJobRepository;
import com.omninest.modules.music.repository.MusicTrackRepository;
import com.omninest.modules.notification.service.NotificationService;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Pageable;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionStatus;

class MusicScrapeServiceTest {
    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID TRACK_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");

    private final MusicTrackRepository trackRepository = mock(MusicTrackRepository.class);
    private final MusicAlbumRepository albumRepository = mock(MusicAlbumRepository.class);
    private final MusicArtistRepository artistRepository = mock(MusicArtistRepository.class);
    private final MusicFavoriteRepository favoriteRepository = mock(MusicFavoriteRepository.class);
    private final MusicPlayHistoryRepository playHistoryRepository = mock(MusicPlayHistoryRepository.class);
    private final FileQueryService fileQueryService = mock(FileQueryService.class);
    private final FileDeletionService fileDeletionService = mock(FileDeletionService.class);
    private final FileLifecycleGuard fileLifecycleGuard = mock(FileLifecycleGuard.class);
    private final ReadThroughCache readThroughCache = mock(ReadThroughCache.class);
    private final MediaSyncEventService syncEventService = mock(MediaSyncEventService.class);
    private final MusicLibraryProperties musicLibraryProperties = new MusicLibraryProperties();
    private final MusicLibraryService musicLibraryService = new MusicLibraryService(
            trackRepository,
            albumRepository,
            artistRepository,
            favoriteRepository,
            playHistoryRepository,
            fileDeletionService,
            fileQueryService,
            fileLifecycleGuard,
            readThroughCache,
            syncEventService,
            musicLibraryProperties,
            mock(SharedSpaceAccessQuery.class)
    );
    private final MusicScanJobRepository scanJobRepository = mock(MusicScanJobRepository.class);
    private final MusicCatalogService catalogService = mock(MusicCatalogService.class);
    private final MusicMetadataProvider metadataProvider = mock(MusicMetadataProvider.class);
    private final NotificationService notificationService =
            mock(NotificationService.class);
    private final DerivedAssetStorageService derivedAssetStorageService =
            mock(DerivedAssetStorageService.class);
    private final TaskRecordService taskRecordService = mock(TaskRecordService.class);
    private final TaskDispatchService taskDispatchService = mock(TaskDispatchService.class);
    private final PlatformTransactionManager transactionManager = mock(PlatformTransactionManager.class);
    private final MusicScrapeService scrapeService = new MusicScrapeService(
            trackRepository,
            favoriteRepository,
            scanJobRepository,
            musicLibraryService,
            notificationService,
            catalogService,
            mock(MusicCoverRetentionService.class),
            derivedAssetStorageService,
            List.of(metadataProvider),
            taskRecordService,
            taskDispatchService,
            mock(com.omninest.modules.task.service.TaskHeartbeatRunner.class),
            transactionManager
    );

    @BeforeEach
    void setUpTaskClaim() {
        scrapeService.initTransactionTemplate();
        when(taskRecordService.claimForExecution(any(UUID.class), any(String.class))).thenReturn(true);
        when(transactionManager.getTransaction(any())).thenReturn(mock(TransactionStatus.class));
    }

    @Test
    void scrapeLibraryCreatesUnifiedSystemTaskAndQueuesWorkerEvent() {
        when(scanJobRepository.save(any(MusicScanJob.class))).thenAnswer(invocation -> invocation.getArgument(0));

        var dto = scrapeService.scrapeLibrary(OWNER_ID, true);

        assertThat(dto.status()).isEqualTo(TaskStatus.QUEUED.getValue());
        assertThat(dto.message()).isEqualTo("音乐元数据刮削任务已排队");
        verify(taskRecordService).createQueuedTask(
                eq(dto.id()),
                eq(OWNER_ID),
                eq("MUSIC_SCRAPE"),
                eq(QueueNames.MUSIC_SCRAPE_ROUTING_KEY),
                any()
        );
        verify(taskDispatchService).enqueue(
                eq(dto.id()),
                eq(QueueNames.TASK_EXCHANGE),
                eq(QueueNames.MUSIC_SCRAPE_ROUTING_KEY),
                any(MusicScrapeEvent.class));
    }

    @Test
    void applyCandidateUpdatesTrackAndRefreshesStatistics() {
        MusicTrack track = new MusicTrack();
        track.setId(TRACK_ID);
        track.setOwnerUserId(OWNER_ID);
        track.setFileNodeId(UUID.fromString("30000000-0000-0000-0000-000000000001"));
        track.setArtistId(UUID.fromString("40000000-0000-0000-0000-000000000001"));
        track.setAlbumId(UUID.fromString("50000000-0000-0000-0000-000000000001"));
        track.setTitle("Fallback Title");
        track.setArtistName("Fallback Artist");
        track.setAlbumTitle("Fallback Album");
        track.setProviderMetadata(new LinkedHashMap<>());
        when(trackRepository.findByIdAndOwnerUserId(TRACK_ID, OWNER_ID)).thenReturn(Optional.of(track));
        when(trackRepository.save(any(MusicTrack.class))).thenAnswer(invocation -> invocation.getArgument(0));
        when(favoriteRepository.findByOwnerUserIdAndTrackId(OWNER_ID, TRACK_ID)).thenReturn(Optional.empty());

        MusicArtist artist = new MusicArtist();
        artist.setId(UUID.fromString("40000000-0000-0000-0000-000000000002"));
        artist.setOwnerUserId(OWNER_ID);
        artist.setName("Omni Band");
        when(catalogService.resolveArtist(eq(OWNER_ID), eq("Omni Band"), eq("artist-1"), any()))
                .thenReturn(artist);
        MusicAlbum album = new MusicAlbum();
        album.setId(UUID.fromString("50000000-0000-0000-0000-000000000002"));
        album.setOwnerUserId(OWNER_ID);
        album.setTitle("City Lights");
        when(catalogService.resolveAlbum(
                eq(OWNER_ID),
                eq("City Lights"),
                eq("Omni Band"),
                eq(LocalDate.parse("2024-01-02")),
                eq("rel-1"),
                eq("rg-1"),
                any()
        )).thenReturn(album);
        doNothing().when(catalogService).refreshStatistics(any(), any(), any(), any());
        UUID coverFileId = UUID.fromString("60000000-0000-0000-0000-000000000001");
        when(derivedAssetStorageService.storeRemote(any())).thenReturn(coverFileId);
        when(fileQueryService.createDownloadUrlAs(OWNER_ID, coverFileId))
                .thenReturn(new FileDownloadUrlDto(
                        coverFileId,
                        "cover.jpg",
                        "https://minio.example/cover.jpg",
                        Instant.now().plusSeconds(900)
                ));

        MusicScrapeApplyRequest request = new MusicScrapeApplyRequest(
                "MusicBrainz",
                "rec-1",
                "Night Drive",
                "Omni Band",
                "City Lights",
                LocalDate.parse("2024-01-02"),
                245,
                1,
                1,
                "https://coverartarchive.org/release/rel-1/front-500",
                92,
                null,
                new LinkedHashMap<>(Map.of(
                        "musicbrainzRecordingId", "rec-1",
                        "musicbrainzReleaseId", "rel-1",
                        "musicbrainzReleaseGroupId", "rg-1",
                        "musicbrainzArtistId", "artist-1"
                )),
                new LinkedHashMap<>(Map.of(
                        "provider", "MusicBrainz",
                        "coverUrl", "https://coverartarchive.org/release/rel-1/front-500"
                ))
        );

        var dto = scrapeService.applyCandidate(OWNER_ID, TRACK_ID, request);

        assertThat(dto.title()).isEqualTo("Night Drive");
        assertThat(dto.artistName()).isEqualTo("Omni Band");
        assertThat(dto.albumTitle()).isEqualTo("City Lights");
        // 封面已下载到 MinIO，coverUrl 应为稳定鉴权 API 路径（coverFileId 优先于外部 URL）
        assertThat(dto.coverUrl()).isEqualTo("/api/v1/music/covers/" + coverFileId);
        assertThat(track.getCoverFileId()).isEqualTo(coverFileId);
        assertThat(track.getMetadataStatus()).isEqualTo("MATCHED");
        assertThat(track.getExternalIds()).containsEntry("musicbrainzRecordingId", "rec-1");
    }

    @Test
    void executeScrapeLibraryReassignsPostMergeVersionOnEverySave() {
        UUID jobId = UUID.fromString("70000000-0000-0000-0000-000000000001");
        MusicScanJob job = queuedJob(jobId);
        when(scanJobRepository.findById(jobId)).thenReturn(Optional.of(job));
        List<Long> savedVersions = new ArrayList<>();
        doAnswer(invocation -> {
            MusicScanJob saved = invocation.getArgument(0);
            savedVersions.add(saved.getVersion());
            // 模拟 Hibernate merge：每次保存后 version 前进，返回实例携带新版本号。
            saved.setVersion(saved.getVersion() == null ? 1L : saved.getVersion() + 1L);
            return saved;
        }).when(scanJobRepository).save(any(MusicScanJob.class));

        MusicTrack track = new MusicTrack();
        track.setId(TRACK_ID);
        track.setOwnerUserId(OWNER_ID);
        when(trackRepository.countVisibleByOwnerUserId(OWNER_ID)).thenReturn(1L);
        when(favoriteRepository.findFavoriteTrackIdsByOwnerUserId(OWNER_ID)).thenReturn(List.of());
        when(trackRepository.findScrapePageAfter(eq(OWNER_ID), any(UUID.class), any(Pageable.class)))
                .thenReturn(List.of(track));
        when(metadataProvider.providerName()).thenReturn("MusicBrainz");
        when(metadataProvider.search(any())).thenReturn(List.of());

        scrapeService.executeScrapeLibrary(jobId, OWNER_ID, false);

        // 修复前 save() 返回值被丢弃，三次保存都携带初始版本 0，
        // 第二次起在真实 Hibernate 下必然触发乐观锁异常。
        assertThat(savedVersions).containsExactly(0L, 1L, 2L);
        assertThat(job.getStatus()).isEqualTo(TaskStatus.COMPLETED.getValue());
    }

    @Test
    void executeScrapeLibraryFailurePathRewritesTerminalStateOnReloadedEntity() {
        UUID jobId = UUID.fromString("70000000-0000-0000-0000-000000000002");
        MusicScanJob job = queuedJob(jobId);
        when(scanJobRepository.findById(jobId)).thenReturn(Optional.of(job));
        List<String> savedStatuses = new ArrayList<>();
        doAnswer(invocation -> {
            MusicScanJob saved = invocation.getArgument(0);
            savedStatuses.add(saved.getStatus());
            saved.setVersion(saved.getVersion() == null ? 1L : saved.getVersion() + 1L);
            return saved;
        }).when(scanJobRepository).save(any(MusicScanJob.class));

        when(trackRepository.countVisibleByOwnerUserId(OWNER_ID)).thenReturn(1L);
        when(favoriteRepository.findFavoriteTrackIdsByOwnerUserId(OWNER_ID))
                .thenThrow(new IllegalStateException("存储层不可用"));

        try {
            scrapeService.executeScrapeLibrary(jobId, OWNER_ID, false);
            throw new AssertionError("失败路径必须向外抛出原始异常");
        } catch (IllegalStateException expected) {
            assertThat(expected.getMessage()).isEqualTo("存储层不可用");
        }

        // 失败收尾必须按 id 重新加载最新实体后再写状态。
        verify(scanJobRepository, times(2)).findById(jobId);
        // 瞬态失败且仍有重试额度：领域行保持运行中并标注等待重试，
        // sys_tasks 交给重试服务置 RETRY_WAIT。写 FAILED（终态）会让重试消息被状态守卫丢掉。
        assertThat(savedStatuses).containsExactly(TaskStatus.RUNNING.getValue(), TaskStatus.RUNNING.getValue());
        assertThat(job.getMessage()).contains("等待重试");
        verify(taskRecordService, never()).markCompleted(any(UUID.class), any());
    }

    @Test
    void executeScrapeLibraryBusinessErrorWritesTerminalFailure() {
        UUID jobId = UUID.fromString("70000000-0000-0000-0000-000000000003");
        MusicScanJob job = queuedJob(jobId);
        when(scanJobRepository.findById(jobId)).thenReturn(Optional.of(job));
        doAnswer(invocation -> invocation.getArgument(0))
                .when(scanJobRepository).save(any(MusicScanJob.class));
        when(trackRepository.countVisibleByOwnerUserId(OWNER_ID)).thenReturn(1L);
        when(favoriteRepository.findFavoriteTrackIdsByOwnerUserId(OWNER_ID))
                .thenThrow(new BusinessException(ErrorCode.PARAM_ERROR, "参数错误"));

        assertThatThrownBy(() -> scrapeService.executeScrapeLibrary(jobId, OWNER_ID, false))
                .isInstanceOf(BusinessException.class);

        // 业务错误没有重试价值：领域行直接收口为 FAILED 并只发一条失败通知。
        assertThat(job.getStatus()).isEqualTo(TaskStatus.FAILED.getValue());
        verify(notificationService).notifyOrLog(
                eq(OWNER_ID), eq("TASK_FAILED"), anyString(), anyString(), any());
    }

    @Test
    void applyCandidateFieldDiffOnlyUpdatesSelectedFieldsAndPreservesSnapshot() {
        UUID originalCoverId = UUID.fromString("60000000-0000-0000-0000-000000000099");
        MusicTrack track = new MusicTrack();
        track.setId(TRACK_ID);
        track.setOwnerUserId(OWNER_ID);
        track.setFileNodeId(UUID.fromString("30000000-0000-0000-0000-000000000001"));
        track.setArtistId(UUID.fromString("40000000-0000-0000-0000-000000000001"));
        track.setAlbumId(UUID.fromString("50000000-0000-0000-0000-000000000001"));
        track.setTitle("本地旧标题");
        track.setArtistName("本地歌手");
        track.setAlbumTitle("本地专辑");
        track.setCoverFileId(originalCoverId);
        track.setReleaseDate(LocalDate.parse("2020-01-01"));
        track.setTrackNumber(2);
        track.setDiscNumber(1);
        track.setLyricsTranslation("[00:01.00] Old translation");
        track.setLyricsWords("[1000,500]Old");
        track.setProviderMetadata(new LinkedHashMap<>());
        track.setExternalIds(new LinkedHashMap<>());
        when(trackRepository.findByIdAndOwnerUserId(TRACK_ID, OWNER_ID)).thenReturn(Optional.of(track));
        when(trackRepository.save(any(MusicTrack.class))).thenAnswer(invocation -> invocation.getArgument(0));
        when(favoriteRepository.findByOwnerUserIdAndTrackId(OWNER_ID, TRACK_ID)).thenReturn(Optional.empty());

        MusicScrapeApplyRequest request = new MusicScrapeApplyRequest(
                "iTunes",
                "1001",
                "晴天",
                "周杰伦",
                "叶惠美",
                LocalDate.parse("2003-07-31"),
                269,
                3,
                1,
                "https://is1-ssl.mzstatic.com/image/thumb/Music/v4/a/b/c/600x600bb.jpg",
                95,
                "Mandopop",
                new LinkedHashMap<>(Map.of("itunesTrackId", "1001", "itunesCollectionId", "2001")),
                new LinkedHashMap<>(Map.of("provider", "iTunes")),
                Set.of("title", "lyrics"),
                "[00:01.00] 故事的小黄花"
        );

        var dto = scrapeService.applyCandidate(OWNER_ID, TRACK_ID, request);

        assertThat(dto.title()).isEqualTo("晴天");
        assertThat(dto.artistName()).isEqualTo("本地歌手");
        assertThat(dto.albumTitle()).isEqualTo("本地专辑");
        assertThat(dto.lyricsRaw()).isEqualTo("[00:01.00] 故事的小黄花");
        assertThat(dto.lyricsTranslation()).isNull();
        assertThat(dto.lyricsWords()).isNull();
        assertThat(dto.hasManualOverride()).isTrue();
        assertThat(track.getCoverFileId()).isEqualTo(originalCoverId);
        assertThat(track.getProviderMetadata()).doesNotContainKey("coverUrl");
        assertThat(track.getExternalIds()).containsEntry("itunesTrackId", "1001");
        assertThat(track.getExternalIds()).doesNotContainKey("musicbrainzRecordingId");
        verify(catalogService, never()).resolveArtist(any(), any(), any(), any());
        verify(catalogService, never()).resolveAlbum(any(), any(), any(), any(), any(), any(), any());

        // 恢复原始快照应完整还原原始标题、原歌词与译文、原始发行日期和外部标识。
        assertThat(MusicMetadataService.restoreOriginal(track)).isTrue();
        assertThat(track.getTitle()).isEqualTo("本地旧标题");
        assertThat(track.getLyricsRaw()).isNull();
        assertThat(track.getLyricsTranslation()).isEqualTo("[00:01.00] Old translation");
        assertThat(track.getLyricsWords()).isEqualTo("[1000,500]Old");
        assertThat(track.getCoverFileId()).isEqualTo(originalCoverId);
        assertThat(track.getReleaseDate()).isEqualTo(LocalDate.parse("2020-01-01"));
        assertThat(track.getTrackNumber()).isEqualTo(2);
    }

    @Test
    void candidatesThrowsConfigInvalidWhenAllMatchingProvidersDisabled() {
        MusicTrack track = new MusicTrack();
        track.setId(TRACK_ID);
        track.setOwnerUserId(OWNER_ID);
        track.setTitle("晴天");
        when(trackRepository.findByIdAndOwnerUserId(TRACK_ID, OWNER_ID)).thenReturn(Optional.of(track));
        when(metadataProvider.providerName()).thenReturn("iTunes");
        when(metadataProvider.providerId()).thenReturn("itunes");
        when(metadataProvider.isEnabled()).thenReturn(false);

        assertThatThrownBy(() -> scrapeService.candidates(OWNER_ID, TRACK_ID, null, null, null))
                .isInstanceOfSatisfying(BusinessException.class, ex -> {
                    assertThat(ex.errorCode()).isEqualTo(ErrorCode.MEDIA_PROVIDER_CONFIG_INVALID);
                    assertThat(ex.getMessage()).contains("配置中心");
                });
    }

    private MusicScanJob queuedJob(UUID jobId) {
        MusicScanJob job = new MusicScanJob();
        job.setId(jobId);
        job.setVersion(0L);
        job.setTaskId(jobId);
        job.setOwnerUserId(OWNER_ID);
        job.setStatus(TaskStatus.QUEUED.getValue());
        return job;
    }
}
