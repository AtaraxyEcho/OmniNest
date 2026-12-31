package com.omninest.modules.video.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.enums.ErrorCode;
import com.omninest.modules.file.domain.FilePermission;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.common.messaging.QueueNames;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FilePermissionService;
import com.omninest.modules.task.domain.TaskRecord;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.modules.video.domain.MediaTvSeason;
import com.omninest.modules.video.domain.MediaTvSeries;
import com.omninest.modules.video.domain.MediaType;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.dto.MovieDtos.ScrapeCandidateDto;
import com.omninest.modules.video.event.MediaScrapeRequestedEvent;
import com.omninest.modules.video.repository.MediaTvSeasonRepository;
import com.omninest.modules.video.repository.MediaTvSeriesRepository;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;

/**
 * 影视刮削服务测试。
 *
 * @author OmniNest
 */
class MovieScrapeServiceTest {
    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID FILE_ID = UUID.fromString("30000000-0000-0000-0000-000000000001");
    private static final UUID SERIES_ID = UUID.fromString("40000000-0000-0000-0000-000000000001");
    private static final UUID TASK_ID = UUID.fromString("50000000-0000-0000-0000-000000000001");

    private final FileMetadataQueryService fileMetadataQueryService = Mockito.mock(FileMetadataQueryService.class);
    private final TaskRecordService taskRecordService = Mockito.mock(TaskRecordService.class);
    private final MediaVideoItemRepository videoItemRepository = Mockito.mock(MediaVideoItemRepository.class);
    private final MediaTvSeriesRepository tvSeriesRepository = Mockito.mock(MediaTvSeriesRepository.class);
    private final MediaTvSeasonRepository tvSeasonRepository = Mockito.mock(MediaTvSeasonRepository.class);
    private final SimpleFileNameParser fileNameParser = new SimpleFileNameParser();
    private final TaskDispatchService taskDispatchService = Mockito.mock(TaskDispatchService.class);
    private final FilePermissionService filePermissionService =
            Mockito.mock(FilePermissionService.class);
    private final ReadThroughCache readThroughCache = Mockito.mock(ReadThroughCache.class);
    private final MediaLibraryAccessService mediaLibraryAccessService =
            Mockito.mock(MediaLibraryAccessService.class);
    private final MovieScrapeService scrapeService =
            new MovieScrapeService(fileMetadataQueryService, taskRecordService, videoItemRepository,
                    tvSeriesRepository, tvSeasonRepository, fileNameParser, List.of(),
                    taskDispatchService, filePermissionService, mediaLibraryAccessService,
                    readThroughCache);

    @Test
    void createsScrapeTaskForVideoFile() {
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Inception.2010.1080p.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID))
                .thenReturn(Optional.empty());
        when(videoItemRepository.save(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = scrapeService.createScrapeTask(OWNER_ID, FILE_ID, false);

        assertThat(result.taskId()).isNotNull();
        assertThat(result.status()).isEqualTo("QUEUED");
        verify(taskRecordService).createQueuedTask(
                eq(result.taskId()),
                eq(OWNER_ID),
                eq("MEDIA_SCRAPE"),
                eq(QueueNames.MEDIA_SCRAPE_ROUTING_KEY),
                eq("QUEUED"),
                eq("FILE_NODE"),
                eq(FILE_ID),
                any()
        );
        verify(taskDispatchService).enqueue(
                eq(result.taskId()),
                eq(QueueNames.TASK_EXCHANGE),
                eq(QueueNames.MEDIA_SCRAPE_ROUTING_KEY),
                any(MediaScrapeRequestedEvent.class)
        );
    }

    /**
     * 提供器不可达时接口必须报错：返回空列表会让前端把网络故障渲染成「没有候选」。
     */
    @Test
    void candidatesReportProviderUnavailableInsteadOfEmptyList() {
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Inception.2010.1080p.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID)).thenReturn(Optional.empty());
        MetadataProvider unreachable = new MetadataProvider() {
            @Override
            public String providerName() {
                return "TMDB";
            }

            @Override
            public List<ScrapeCandidateDto> search(FileNameGuess guess) {
                throw new MetadataProviderUnavailableException(
                        providerName(), "ConnectException", new RuntimeException("connect timed out"));
            }
        };
        MovieScrapeService service = new MovieScrapeService(
                fileMetadataQueryService, taskRecordService, videoItemRepository,
                tvSeriesRepository, tvSeasonRepository, fileNameParser, List.of(unreachable),
                taskDispatchService, filePermissionService, mediaLibraryAccessService,
                readThroughCache);

        assertThatThrownBy(() -> service.candidates(OWNER_ID, FILE_ID))
                .isInstanceOfSatisfying(BusinessException.class, exception -> {
                    assertThat(exception.errorCode()).isEqualTo(ErrorCode.MEDIA_PROVIDER_UNREACHABLE);
                    assertThat(exception.getMessage()).contains("TMDB");
                });
    }

    /**
     * 用户手动选候选时，滞留的自动重试任务必须先取消，否则新任务会被静默吞掉。
     */
    @Test
    void manualCandidateCancelsStaleRetryWaitTask() {
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Inception.2010.1080p.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID)).thenReturn(Optional.empty());
        when(videoItemRepository.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
        TaskRecord stale = new TaskRecord();
        stale.setId(TASK_ID);
        stale.setStatus("RETRY_WAIT");
        when(taskRecordService.findActiveResourceTask(
                eq(OWNER_ID), eq("MEDIA_SCRAPE"), any(), any(), any()))
                .thenReturn(Optional.of(stale));

        var result = scrapeService.createScrapeTask(OWNER_ID, FILE_ID, false, "TMDB", "external-1");

        assertThat(result.taskId()).isNotEqualTo(TASK_ID);
        verify(taskRecordService).markCancelled(TASK_ID);
        verify(taskRecordService).createQueuedTask(
                eq(result.taskId()),
                eq(OWNER_ID),
                eq("MEDIA_SCRAPE"),
                eq(QueueNames.MEDIA_SCRAPE_ROUTING_KEY),
                eq("QUEUED"),
                eq("FILE_NODE"),
                eq(FILE_ID),
                any()
        );
    }

    @Test
    void rejectsNonVideoFile() {
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("notes.txt", "text/plain")));

        assertThatThrownBy(() -> scrapeService.createScrapeTask(OWNER_ID, FILE_ID, false))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("不是视频文件");
    }

    @Test
    void reusesActiveSeriesScrapeTaskForAnotherEpisode() {
        MediaVideoItem episode = new MediaVideoItem();
        episode.setOwnerUserId(OWNER_ID);
        episode.setFileNodeId(FILE_ID);
        episode.setMediaType(MediaType.EPISODE.getValue());
        episode.setSeriesId(SERIES_ID);
        episode.setSeasonNumber(1);
        episode.setEpisodeNumber(2);
        MediaTvSeries series = new MediaTvSeries();
        series.setId(SERIES_ID);
        series.setOwnerUserId(OWNER_ID);
        series.setTitle("Foundation");
        TaskRecord activeTask = new TaskRecord();
        activeTask.setId(TASK_ID);
        activeTask.setStatus("RUNNING");
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Foundation.S01E02.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID))
                .thenReturn(Optional.of(episode));
        when(tvSeriesRepository.findById(SERIES_ID)).thenReturn(Optional.of(series));
        when(taskRecordService.findActiveResourceTask(
                eq(OWNER_ID), eq("MEDIA_SCRAPE"), eq("MEDIA_SERIES"), eq(SERIES_ID), any()))
                .thenReturn(Optional.of(activeTask));

        var result = scrapeService.createScrapeTask(OWNER_ID, FILE_ID, false);

        assertThat(result.taskId()).isEqualTo(TASK_ID);
        assertThat(result.status()).isEqualTo("RUNNING");
        verify(taskRecordService, never()).createQueuedTask(
                any(), any(), any(), any(), any(), any(), any(), any());
    }

    @Test
    void libraryManagerScrapeReusesOwnerRowInsteadOfDuplicatingFileNode() {
        UUID uploaderId = UUID.fromString("90000000-0000-0000-0000-000000000009");
        UUID librarySourceId = UUID.fromString("90000000-0000-0000-0000-000000000099");
        MediaVideoItem existing = new MediaVideoItem();
        existing.setOwnerUserId(uploaderId);
        existing.setLibrarySourceId(librarySourceId);
        existing.setFileNodeId(FILE_ID);
        existing.setMediaType(MediaType.MOVIE.getValue());
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID)).thenReturn(Optional.empty());
        when(fileMetadataQueryService.findActiveById(FILE_ID))
                .thenReturn(Optional.of(sharedFile(uploaderId)));
        when(filePermissionService.resolvePermission(FILE_ID, OWNER_ID))
                .thenReturn(new FilePermission(true, true, false, true));
        when(videoItemRepository.findByFileNodeId(FILE_ID)).thenReturn(Optional.of(existing));

        MediaVideoItem result = scrapeService.registerPendingVideo(OWNER_ID, FILE_ID);

        // 一个文件一条业务行：命中既有行必须复用，再插入会撞 uniq_media_video_items_file。
        assertThat(result).isSameAs(existing);
        verify(mediaLibraryAccessService).requireManage(OWNER_ID, librarySourceId);
        Mockito.verify(videoItemRepository, Mockito.never()).save(any());
    }

    @Test
    void fileOwnerScrapeReusesExistingRowForSameFileNode() {
        MediaVideoItem existing = new MediaVideoItem();
        existing.setOwnerUserId(OWNER_ID);
        existing.setFileNodeId(FILE_ID);
        existing.setMediaType(MediaType.MOVIE.getValue());
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Inception.2010.1080p.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID)).thenReturn(Optional.of(existing));

        MediaVideoItem result = scrapeService.registerPendingVideo(OWNER_ID, FILE_ID);

        assertThat(result).isSameAs(existing);
        Mockito.verify(videoItemRepository, Mockito.never()).save(any());
    }

    @Test
    void memberWithoutLibraryManageCannotScrapeForeignRow() {
        UUID uploaderId = UUID.fromString("90000000-0000-0000-0000-000000000010");
        MediaVideoItem existing = new MediaVideoItem();
        existing.setOwnerUserId(uploaderId);
        existing.setFileNodeId(FILE_ID);
        existing.setMediaType(MediaType.MOVIE.getValue());
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID)).thenReturn(Optional.empty());
        when(fileMetadataQueryService.findActiveById(FILE_ID))
                .thenReturn(Optional.of(sharedFile(uploaderId)));
        when(filePermissionService.resolvePermission(FILE_ID, OWNER_ID))
                .thenReturn(new FilePermission(true, false, false, false));
        when(videoItemRepository.findByFileNodeId(FILE_ID)).thenReturn(Optional.of(existing));

        assertThatThrownBy(() -> scrapeService.registerPendingVideo(OWNER_ID, FILE_ID))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode()).isEqualTo(ErrorCode.FORBIDDEN));
    }

    @Test
    void newRowForSharedFileIsOwnedByFileOwnerNotRequester() {
        UUID uploaderId = UUID.fromString("90000000-0000-0000-0000-000000000011");
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID)).thenReturn(Optional.empty());
        when(fileMetadataQueryService.findActiveById(FILE_ID))
                .thenReturn(Optional.of(sharedFile(uploaderId)));
        when(filePermissionService.resolvePermission(FILE_ID, OWNER_ID))
                .thenReturn(new FilePermission(true, true, false, true));
        when(videoItemRepository.findByFileNodeId(FILE_ID)).thenReturn(Optional.empty());
        when(videoItemRepository.save(any())).thenAnswer(invocation -> invocation.getArgument(0));

        MediaVideoItem created = scrapeService.registerPendingVideo(OWNER_ID, FILE_ID);

        // 行 owner 必须是文件所有者：按请求者落行会让非所有者拿到写权限。
        assertThat(created.getOwnerUserId()).isEqualTo(uploaderId);
    }

    private FileDescriptor sharedFile(UUID uploaderId) {
        return new FileDescriptor(
                FILE_ID, uploaderId, null, "FILE", "Inception.2010.1080p.mkv",
                "/Movies/Inception.2010.1080p.mkv", "video/x-matroska", 1024, null,
                "LOCAL", false, true, SpaceType.SHARED, uploaderId, null, null);
    }

    @Test
    void reusesActiveFileNodeTaskOnRepeatedScrape() {
        MediaVideoItem item = new MediaVideoItem();
        item.setOwnerUserId(OWNER_ID);
        item.setFileNodeId(FILE_ID);
        item.setMediaType(MediaType.MOVIE.getValue());
        TaskRecord activeTask = new TaskRecord();
        activeTask.setId(TASK_ID);
        activeTask.setStatus("QUEUED");
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Inception.2010.1080p.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID))
                .thenReturn(Optional.of(item));
        when(taskRecordService.findActiveResourceTask(
                eq(OWNER_ID), eq("MEDIA_SCRAPE"), eq("FILE_NODE"), eq(FILE_ID), any()))
                .thenReturn(Optional.of(activeTask));

        var result = scrapeService.createScrapeTask(OWNER_ID, FILE_ID, false);

        assertThat(result.taskId()).isEqualTo(TASK_ID);
        assertThat(result.status()).isEqualTo("QUEUED");
        assertThat(result.message()).contains("已有刮削任务正在执行");
        verify(taskRecordService, never()).createQueuedTask(
                any(), any(), any(), any(), any(), any(), any(), any());
        Mockito.verifyNoInteractions(taskDispatchService);
    }

    @Test
    void deduplicatesByMovieResourceAfterScraped() {
        UUID movieId = UUID.fromString("60000000-0000-0000-0000-000000000001");
        MediaVideoItem item = new MediaVideoItem();
        item.setOwnerUserId(OWNER_ID);
        item.setFileNodeId(FILE_ID);
        item.setMediaType(MediaType.MOVIE.getValue());
        item.setMovieId(movieId);
        TaskRecord activeTask = new TaskRecord();
        activeTask.setId(TASK_ID);
        activeTask.setStatus("RUNNING");
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Inception.2010.1080p.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID))
                .thenReturn(Optional.of(item));
        when(taskRecordService.findActiveResourceTask(
                eq(OWNER_ID), eq("MEDIA_SCRAPE"), eq("MEDIA_MOVIE"), eq(movieId), any()))
                .thenReturn(Optional.of(activeTask));

        var result = scrapeService.createScrapeTask(OWNER_ID, FILE_ID, false);

        assertThat(result.taskId()).isEqualTo(TASK_ID);
        verify(taskRecordService, never()).createQueuedTask(
                any(), any(), any(), any(), any(), any(), any(), any());
    }

    @Test
    void outboxFailureAbortsTaskCreationAtomically() {
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Inception.2010.1080p.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID))
                .thenReturn(Optional.empty());
        when(videoItemRepository.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
        Mockito.doThrow(new IllegalStateException("broker down"))
                .when(taskDispatchService)
                .enqueue(any(), anyString(), anyString(), any());

        // enqueue 在同一事务内执行：异常上抛使任务记录与投递行一并回滚，不产生僵尸 QUEUED。
        assertThatThrownBy(() -> scrapeService.createScrapeTask(OWNER_ID, FILE_ID, false))
                .isInstanceOf(IllegalStateException.class);
    }

    private FileDescriptor file(String name, String mimeType) {
        return new FileDescriptor(
                FILE_ID, OWNER_ID, null, "FILE", name, "/Movies/" + name,
                mimeType, 1024, null, "LOCAL", false, false,
                SpaceType.PERSONAL, OWNER_ID, null, null);
    }

    private FileDescriptor file(UUID fileId, String name) {
        return new FileDescriptor(
                fileId, OWNER_ID, null, "FILE", name, "/Shows/" + name,
                "video/x-matroska", 1024, null, "LOCAL", false, false,
                SpaceType.PERSONAL, OWNER_ID, null, null);
    }

    @Test
    void batchRegisterResolvesSeriesAndSeasonOncePerShow() {
        UUID secondFileId = UUID.fromString("30000000-0000-0000-0000-000000000002");
        MediaTvSeries series = new MediaTvSeries();
        series.setId(SERIES_ID);
        series.setOwnerUserId(OWNER_ID);
        MediaTvSeason season = new MediaTvSeason();
        season.setId(UUID.fromString("40000000-0000-0000-0000-000000000002"));
        season.setOwnerUserId(OWNER_ID);
        season.setSeriesId(SERIES_ID);
        season.setSeasonNumber(1);
        when(tvSeriesRepository
                .findFirstByOwnerUserIdAndLibrarySourceIdIsNullAndTitleIgnoreCaseOrderByCreatedAtAsc(
                        eq(OWNER_ID), anyString()))
                .thenReturn(Optional.of(series));
        when(tvSeasonRepository.findByOwnerUserIdAndSeriesIdAndSeasonNumber(OWNER_ID, SERIES_ID, 1))
                .thenReturn(Optional.of(season));
        when(videoItemRepository.saveAll(Mockito.<List<MediaVideoItem>>any()))
                .thenAnswer(invocation -> invocation.getArgument(0));

        int registered = scrapeService.registerPendingVideosBatch(
                OWNER_ID,
                List.of(file(FILE_ID, "Show.S01E02.1080p.mkv"), file(secondFileId, "Show.S01E03.1080p.mkv")),
                Map.of());

        assertThat(registered).isEqualTo(2);
        // 同一部剧的两集共用一次系列定位与一次季定位。
        verify(tvSeriesRepository, times(1))
                .findFirstByOwnerUserIdAndLibrarySourceIdIsNullAndTitleIgnoreCaseOrderByCreatedAtAsc(
                        eq(OWNER_ID), anyString());
        verify(tvSeasonRepository, times(1))
                .findByOwnerUserIdAndSeriesIdAndSeasonNumber(OWNER_ID, SERIES_ID, 1);
        ArgumentCaptor<List<MediaVideoItem>> captor = ArgumentCaptor.forClass(List.class);
        verify(videoItemRepository).saveAll(captor.capture());
        assertThat(captor.getValue())
                .extracting(MediaVideoItem::getSeriesId)
                .containsExactly(SERIES_ID, SERIES_ID);
    }

    @Test
    void candidatesSupportCustomQueryYearAndProviderFilter() {
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Wrong.Name.2010.1080p.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID)).thenReturn(Optional.empty());
        MetadataProvider tmdb = Mockito.mock(MetadataProvider.class);
        when(tmdb.providerName()).thenReturn("TMDB");
        when(tmdb.isEnabled()).thenReturn(true);
        when(tmdb.isConfigured()).thenReturn(true);
        when(tmdb.search(any())).thenReturn(List.of());
        MetadataProvider other = Mockito.mock(MetadataProvider.class);
        when(other.providerName()).thenReturn("OTHER");
        when(other.isEnabled()).thenReturn(true);
        when(other.isConfigured()).thenReturn(true);

        MovieScrapeService service = new MovieScrapeService(
                fileMetadataQueryService, taskRecordService, videoItemRepository,
                tvSeriesRepository, tvSeasonRepository, fileNameParser, List.of(tmdb, other),
                taskDispatchService, filePermissionService, mediaLibraryAccessService,
                readThroughCache);

        service.candidates(OWNER_ID, FILE_ID, "Blade Runner 2049", 2017, "TMDB");

        ArgumentCaptor<FileNameGuess> guessCaptor = ArgumentCaptor.forClass(FileNameGuess.class);
        verify(tmdb).search(guessCaptor.capture());
        verify(other, never()).search(any());
        assertThat(guessCaptor.getValue().title()).isEqualTo("Blade Runner 2049");
        assertThat(guessCaptor.getValue().year()).isEqualTo(2017);
    }

    @Test
    void candidatesThrowsConfigInvalidWhenProviderDisabledOrMissingCredentials() {
        when(fileMetadataQueryService.findOwnedActive(OWNER_ID, FILE_ID))
                .thenReturn(Optional.of(file("Inception.2010.1080p.mkv", "video/x-matroska")));
        when(videoItemRepository.findByFileNodeId(FILE_ID)).thenReturn(Optional.empty());
        MetadataProvider disabledTmdb = Mockito.mock(MetadataProvider.class);
        when(disabledTmdb.providerName()).thenReturn("TMDB");
        when(disabledTmdb.isEnabled()).thenReturn(false);

        MovieScrapeService disabledService = new MovieScrapeService(
                fileMetadataQueryService, taskRecordService, videoItemRepository,
                tvSeriesRepository, tvSeasonRepository, fileNameParser, List.of(disabledTmdb),
                taskDispatchService, filePermissionService, mediaLibraryAccessService,
                readThroughCache);

        assertThatThrownBy(() -> disabledService.candidates(OWNER_ID, FILE_ID))
                .isInstanceOfSatisfying(BusinessException.class, ex -> {
                    assertThat(ex.errorCode()).isEqualTo(ErrorCode.MEDIA_PROVIDER_CONFIG_INVALID);
                    assertThat(ex.getMessage()).contains("尚未开启");
                });

        MetadataProvider unconfiguredTmdb = Mockito.mock(MetadataProvider.class);
        when(unconfiguredTmdb.providerName()).thenReturn("TMDB");
        when(unconfiguredTmdb.isEnabled()).thenReturn(true);
        when(unconfiguredTmdb.isConfigured()).thenReturn(false);

        MovieScrapeService unconfiguredService = new MovieScrapeService(
                fileMetadataQueryService, taskRecordService, videoItemRepository,
                tvSeriesRepository, tvSeasonRepository, fileNameParser, List.of(unconfiguredTmdb),
                taskDispatchService, filePermissionService, mediaLibraryAccessService,
                readThroughCache);

        assertThatThrownBy(() -> unconfiguredService.candidates(OWNER_ID, FILE_ID))
                .isInstanceOfSatisfying(BusinessException.class, ex -> {
                    assertThat(ex.errorCode()).isEqualTo(ErrorCode.MEDIA_PROVIDER_CONFIG_INVALID);
                    assertThat(ex.getMessage()).contains("API Key");
                });
    }

    @Test
    void previewImageDelegatesToSupportingProvider() {
        byte[] sample = new byte[]{1, 2, 3, 4};
        MetadataProvider tmdb = new MetadataProvider() {
            @Override
            public String providerName() {
                return "TMDB";
            }

            @Override
            public List<ScrapeCandidateDto> search(FileNameGuess guess) {
                return List.of();
            }

            @Override
            public Optional<ImagePreview> downloadImagePreview(String imageUrl) {
                return Optional.of(new ImagePreview(sample, "image/jpeg"));
            }
        };
        MovieScrapeService service = new MovieScrapeService(
                fileMetadataQueryService, taskRecordService, videoItemRepository,
                tvSeriesRepository, tvSeasonRepository, fileNameParser, List.of(tmdb),
                taskDispatchService, filePermissionService, mediaLibraryAccessService,
                readThroughCache);

        MetadataProvider.ImagePreview preview = service.previewImage("https://image.tmdb.org/t/p/w500/demo.jpg");
        assertThat(preview).isNotNull();
        assertThat(preview.content()).isEqualTo(sample);
        assertThat(preview.mimeType()).isEqualTo("image/jpeg");
    }
}
