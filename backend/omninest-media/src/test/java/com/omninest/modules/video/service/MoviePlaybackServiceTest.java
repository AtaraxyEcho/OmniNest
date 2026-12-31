package com.omninest.modules.video.service;
import com.omninest.modules.media.config.MediaProcessingLimitsProperties;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.RequestPrincipal;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.media.domain.MediaPlaybackProgress;
import com.omninest.modules.media.domain.MediaPlaybackType;
import com.omninest.modules.media.service.MediaPlaybackProgressService;
import com.omninest.modules.video.domain.MediaSubtitleTrack;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.repository.MediaMovieRepository;
import com.omninest.modules.video.repository.MediaSubtitleTrackRepository;
import com.omninest.modules.video.repository.MediaTvEpisodeRepository;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import com.omninest.modules.video.repository.MediaWatchHistoryRepository;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.SimpleTransactionStatus;

/**
 * 影视播放服务单元测试。
 *
 * @author OmniNest
 */
class MoviePlaybackServiceTest {
    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID VIEWER_ID = UUID.fromString("50000000-0000-0000-0000-000000000001");
    private static final RequestPrincipal REQUESTER = RequestPrincipal.credential(() -> OWNER_ID);
    private static final RequestPrincipal VIEWER = RequestPrincipal.credential(() -> VIEWER_ID);
    private static final UUID MOVIE_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID FILE_ID = UUID.fromString("30000000-0000-0000-0000-000000000001");
    private static final UUID SUBTITLE_ID = UUID.fromString("40000000-0000-0000-0000-000000000001");

    private final MediaVideoItemRepository videoItemRepository = mock(MediaVideoItemRepository.class);
    private final MediaMovieRepository movieRepository = mock(MediaMovieRepository.class);
    private final MediaTvEpisodeRepository episodeRepository = mock(MediaTvEpisodeRepository.class);
    private final MediaPlaybackProgressService progressService =
            mock(MediaPlaybackProgressService.class);
    private final MediaSubtitleTrackRepository subtitleTrackRepository =
            mock(MediaSubtitleTrackRepository.class);
    private final FileQueryService fileQueryService = mock(FileQueryService.class);
    private final MediaWatchHistoryRepository historyRepository =
            mock(MediaWatchHistoryRepository.class);
    private final MovieTaskService movieTaskService = mock(MovieTaskService.class);
    private final MediaRuntimeConfigService mediaRuntimeConfigService = mock(MediaRuntimeConfigService.class);
    private final PlatformTransactionManager transactionManager = mock(PlatformTransactionManager.class);
    private final VideoTranscodeService videoTranscodeService = mock(VideoTranscodeService.class);
    private final MediaContentAccessService mediaContentAccessService = mock(MediaContentAccessService.class);
    private final MediaPlaybackTokenService mediaPlaybackTokenService = mock(MediaPlaybackTokenService.class);

    private final MoviePlaybackService playbackService = new MoviePlaybackService(
            videoItemRepository, movieRepository, episodeRepository, progressService,
            subtitleTrackRepository, fileQueryService, historyRepository,
            movieTaskService, new MediaProcessingLimitsProperties(), mediaRuntimeConfigService, transactionManager, videoTranscodeService,
            mediaContentAccessService, mediaPlaybackTokenService);

    @Test
    void writeSubtitleContentStreamsOwnedFileThroughFileService() throws Exception {
        MediaSubtitleTrack track = new MediaSubtitleTrack();
        track.setId(SUBTITLE_ID);
        track.setOwnerUserId(OWNER_ID);
        track.setFileNodeId(FILE_ID);
        when(subtitleTrackRepository.findById(SUBTITLE_ID)).thenReturn(Optional.of(track));
        MediaVideoItem item = new MediaVideoItem();
        item.setOwnerUserId(OWNER_ID);
        item.setId(MOVIE_ID);
        track.setVideoItemId(MOVIE_ID);
        when(mediaContentAccessService.requireReadableVideo(OWNER_ID, MOVIE_ID)).thenReturn(item);
        when(fileQueryService.openOwnedFileContent(OWNER_ID, FILE_ID)).thenReturn(new FileContentStream(
                new ByteArrayInputStream("WEBVTT\n\n00:00.000 --> 00:01.000\n字幕".getBytes(StandardCharsets.UTF_8)),
                "subtitle.vtt",
                45,
                "text/vtt"
        ));

        ByteArrayOutputStream out = new ByteArrayOutputStream();
        playbackService.writeSubtitleContent(OWNER_ID, SUBTITLE_ID, out);

        String content = out.toString(StandardCharsets.UTF_8);
        assertThat(content).contains("WEBVTT").contains("字幕");
    }

    @Test
    void requireSubtitleContentAccessRejectsMissingTrackBeforeResponseHeaders() {
        when(subtitleTrackRepository.findById(SUBTITLE_ID)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> playbackService.requireSubtitleContentAccess(OWNER_ID, SUBTITLE_ID))
                .isInstanceOf(BusinessException.class)
                .extracting(exception -> ((BusinessException) exception).errorCode())
                .isEqualTo(ErrorCode.MEDIA_NOT_FOUND);
        verifyNoInteractions(mediaContentAccessService);
    }

    @Test
    void playbackPlanUsesFileDownloadUrlAndSavedProgress() {
        // 让 TransactionTemplate 正常执行回调
        TransactionStatus txStatus = new SimpleTransactionStatus();
        when(transactionManager.getTransaction(any())).thenReturn(txStatus);

        MediaVideoItem movie = new MediaVideoItem();
        movie.setId(MOVIE_ID);
        movie.setOwnerUserId(OWNER_ID);
        movie.setFileNodeId(FILE_ID);
        movie.setContainerFormat("mp4");
        movie.setVideoCodec("h264");
        movie.setAudioCodec("aac");
        movie.setMetadataStatus("MATCHED");

        MediaPlaybackProgress progress = new MediaPlaybackProgress();
        progress.setPositionSeconds(600);
        progress.setDurationSeconds(7200);

        when(mediaContentAccessService.requireReadableVideo(OWNER_ID, MOVIE_ID)).thenReturn(movie);
        when(mediaPlaybackTokenService.issue(OWNER_ID, MOVIE_ID)).thenReturn(
                new MediaPlaybackTokenService.IssuedMediaToken(
                        "media-token",
                        Instant.parse("2026-05-21T11:00:00Z")
                )
        );
        when(progressService.find(OWNER_ID, MediaPlaybackType.VIDEO, MOVIE_ID.toString()))
                .thenReturn(Optional.of(progress));
        when(subtitleTrackRepository.findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(OWNER_ID, MOVIE_ID))
                .thenReturn(List.of());
        when(fileQueryService.createDownloadUrl(REQUESTER, FILE_ID)).thenReturn(new FileDownloadUrlDto(
                FILE_ID,
                "inception.mp4",
                "http://localhost:9000/video.mp4",
                Instant.parse("2026-05-21T11:00:00Z")
        ));

        var plan = playbackService.playbackPlan(REQUESTER, MOVIE_ID);

        assertThat(plan.mode()).isEqualTo("DIRECT_PLAY");
        assertThat(plan.url()).isEqualTo("http://localhost:9000/video.mp4");
        assertThat(plan.positionSeconds()).isEqualTo(600);
        assertThat(plan.container()).isEqualTo("mp4");
    }

    @Test
    void playbackPlanSignsOriginalAsRequesterSoBrowseOnlyMemberIsRefused() {
        MediaVideoItem movie = sharedMovieOwnedBySomeoneElse();
        stubTransaction();
        when(mediaContentAccessService.requireReadableVideo(VIEWER_ID, MOVIE_ID)).thenReturn(movie);
        when(mediaPlaybackTokenService.issue(VIEWER_ID, MOVIE_ID)).thenReturn(
                new MediaPlaybackTokenService.IssuedMediaToken("media-token", Instant.parse("2026-05-21T11:00:00Z")));
        when(subtitleTrackRepository.findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(OWNER_ID, MOVIE_ID))
                .thenReturn(List.of());
        // File 模块对无 CAN_DOWNLOAD 的共享成员按请求者拒绝；播放计划不得改用条目所有者绕开这一判定。
        when(fileQueryService.createDownloadUrl(VIEWER, FILE_ID))
                .thenThrow(new BusinessException(
                        ErrorCode.DOWNLOAD_PERMISSION_REQUIRED, "无下载权限"));

        assertThatThrownBy(() -> playbackService.playbackPlan(VIEWER, MOVIE_ID))
                .isInstanceOf(BusinessException.class)
                .extracting(exception -> ((BusinessException) exception).errorCode())
                .isEqualTo(ErrorCode.DOWNLOAD_PERMISSION_REQUIRED);
        verify(fileQueryService, never())
                .createDownloadUrl(RequestPrincipal.credential(() -> OWNER_ID), FILE_ID);
    }

    @Test
    void playbackPlanSignsOriginalAsRequesterForDownloadCapableMember() {
        MediaVideoItem movie = sharedMovieOwnedBySomeoneElse();
        stubTransaction();
        when(mediaContentAccessService.requireReadableVideo(VIEWER_ID, MOVIE_ID)).thenReturn(movie);
        when(mediaPlaybackTokenService.issue(VIEWER_ID, MOVIE_ID)).thenReturn(
                new MediaPlaybackTokenService.IssuedMediaToken("media-token", Instant.parse("2026-05-21T11:00:00Z")));
        when(subtitleTrackRepository.findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(OWNER_ID, MOVIE_ID))
                .thenReturn(List.of());
        when(fileQueryService.createDownloadUrl(VIEWER, FILE_ID)).thenReturn(new FileDownloadUrlDto(
                FILE_ID, "inception.mp4", "http://localhost:9000/shared.mp4", Instant.parse("2026-05-21T11:00:00Z")));

        var plan = playbackService.playbackPlan(VIEWER, MOVIE_ID);

        assertThat(plan.url()).isEqualTo("http://localhost:9000/shared.mp4");
        verify(fileQueryService).createDownloadUrl(VIEWER, FILE_ID);
    }

    private void stubTransaction() {
        when(transactionManager.getTransaction(any())).thenReturn(new SimpleTransactionStatus());
    }

    @Test
    void autoTriggeredTranscodeTaskIsOwnedByRequester() {
        MediaVideoItem movie = sharedMovieOwnedBySomeoneElse();
        movie.setContainerFormat("avi");
        stubTransaction();
        when(mediaRuntimeConfigService.transcodeEnabled()).thenReturn(true);
        when(mediaContentAccessService.requireReadableVideo(VIEWER_ID, MOVIE_ID)).thenReturn(movie);
        when(mediaPlaybackTokenService.issue(VIEWER_ID, MOVIE_ID)).thenReturn(
                new MediaPlaybackTokenService.IssuedMediaToken("media-token", Instant.parse("2026-05-21T11:00:00Z")));
        when(subtitleTrackRepository.findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(OWNER_ID, MOVIE_ID))
                .thenReturn(List.of());
        when(fileQueryService.createDownloadUrl(VIEWER, FILE_ID)).thenReturn(new FileDownloadUrlDto(
                FILE_ID, "film.avi", "http://localhost:9000/film.avi", Instant.parse("2026-05-21T11:00:00Z")));
        when(videoItemRepository.findByOwnerUserIdAndSourceVideoItemIdAndVersionLabel(
                OWNER_ID, MOVIE_ID, "AUDIO_ONLY")).thenReturn(Optional.empty());

        playbackService.playbackPlan(VIEWER, MOVIE_ID);

        // 任务记在请求者名下：记成片库所有者会让观看者既看不到也取消不了自己触发的作业。
        verify(movieTaskService).createTranscodeTask(VIEWER_ID, MOVIE_ID, true);
    }

    private MediaVideoItem sharedMovieOwnedBySomeoneElse() {
        MediaVideoItem movie = new MediaVideoItem();
        movie.setId(MOVIE_ID);
        movie.setOwnerUserId(OWNER_ID);
        movie.setFileNodeId(FILE_ID);
        movie.setContainerFormat("mp4");
        movie.setVideoCodec("h264");
        movie.setAudioCodec("aac");
        movie.setMetadataStatus("MATCHED");
        return movie;
    }

    @Test
    void matroskaAv1OpusPlaysDirectAsWebmFamily() {
        MediaVideoItem movie = new MediaVideoItem();
        movie.setId(MOVIE_ID);
        movie.setOwnerUserId(OWNER_ID);
        movie.setFileNodeId(FILE_ID);
        movie.setContainerFormat("MATROSKA,WEBM");
        movie.setVideoCodec("AV1");
        movie.setAudioCodec("OPUS");
        movie.setMetadataStatus("MATCHED");

        when(mediaContentAccessService.requireReadableVideo(OWNER_ID, MOVIE_ID)).thenReturn(movie);
        when(mediaPlaybackTokenService.issue(OWNER_ID, MOVIE_ID)).thenReturn(
                new MediaPlaybackTokenService.IssuedMediaToken(
                        "media-token",
                        Instant.parse("2026-05-21T11:00:00Z")
                )
        );
        when(progressService.find(OWNER_ID, MediaPlaybackType.VIDEO, MOVIE_ID.toString()))
                .thenReturn(Optional.empty());
        when(subtitleTrackRepository.findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(OWNER_ID, MOVIE_ID))
                .thenReturn(List.of());
        when(fileQueryService.createDownloadUrl(REQUESTER, FILE_ID)).thenReturn(new FileDownloadUrlDto(
                FILE_ID,
                "night.webm",
                "http://localhost:9000/night.webm",
                Instant.parse("2026-05-21T11:00:00Z")
        ));

        var plan = playbackService.playbackPlan(REQUESTER, MOVIE_ID);

        assertThat(plan.mode())
                .as("matroska 容器中 av1+opus 属 WebM 家族，应直接播放")
                .isEqualTo("DIRECT_PLAY");
        assertThat(plan.previewFrameUrlTemplate())
                .isEqualTo("/api/v1/public/video/items/" + MOVIE_ID + "/preview-frame?token=media-token");
    }

    @Test
    void previewFramesBuildsSampledKeyframeUrlsWithinDuration() {
        MediaVideoItem movie = new MediaVideoItem();
        movie.setId(MOVIE_ID);
        movie.setOwnerUserId(OWNER_ID);
        movie.setFileNodeId(FILE_ID);
        movie.setDurationSeconds(120);
        when(mediaContentAccessService.requireReadableVideo(OWNER_ID, MOVIE_ID)).thenReturn(movie);
        when(progressService.find(OWNER_ID, MediaPlaybackType.VIDEO, MOVIE_ID.toString()))
                .thenReturn(Optional.empty());
        when(mediaPlaybackTokenService.issuePreview(OWNER_ID, MOVIE_ID)).thenReturn(
                new MediaPlaybackTokenService.IssuedMediaToken(
                        "preview-token",
                        Instant.parse("2026-05-21T11:00:00Z")
                )
        );

        var result = playbackService.previewFrames(OWNER_ID, MOVIE_ID, 6);

        assertThat(result.videoItemId()).isEqualTo(MOVIE_ID);
        assertThat(result.durationSeconds()).isEqualTo(120L);
        assertThat(result.frameUrlTemplate())
                .isEqualTo("/api/v1/public/video/items/" + MOVIE_ID + "/preview-frame?token=preview-token");
        assertThat(result.frames()).hasSize(6);
        assertThat(result.frames().getFirst().positionSeconds()).isBetween(1L, 20L);
        assertThat(result.frames().getLast().url()).contains("&t=");
    }

    @Test
    void previewFrameAndClipEndpointsUsePreviewTokenGrant() {
        VideoPreviewThumbnailService thumbnailService = mock(VideoPreviewThumbnailService.class);
        VideoPreviewClipService clipService = mock(VideoPreviewClipService.class);
        MoviePlaybackService serviceWithPreview = new MoviePlaybackService(
                videoItemRepository,
                movieRepository,
                episodeRepository,
                progressService,
                subtitleTrackRepository,
                fileQueryService,
                historyRepository,
                movieTaskService,
                new MediaProcessingLimitsProperties(),
                mediaRuntimeConfigService,
                transactionManager,
                videoTranscodeService,
                mediaContentAccessService,
                mediaPlaybackTokenService,
                thumbnailService,
                clipService
        );
        MediaVideoItem movie = new MediaVideoItem();
        movie.setId(MOVIE_ID);
        movie.setOwnerUserId(OWNER_ID);
        movie.setFileNodeId(FILE_ID);
        movie.setDurationSeconds(120);
        when(mediaContentAccessService.requirePreviewTokenVideoAccess("preview-token", MOVIE_ID))
                .thenReturn(new MediaContentAccessService.TokenVideoAccess(movie, OWNER_ID));
        when(thumbnailService.loadOrExtractFrame(movie, 10L))
                .thenReturn(Optional.of(new byte[]{1, 2, 3}));
        when(clipService.loadCachedClip(movie))
                .thenReturn(Optional.of(new byte[]{4, 5, 6}));

        assertThat(serviceWithPreview.loadPreviewFrameByToken("preview-token", MOVIE_ID, 10L))
                .contains(new byte[]{1, 2, 3});
        assertThat(serviceWithPreview.loadPreviewClipByToken("preview-token", MOVIE_ID))
                .contains(new byte[]{4, 5, 6});

        verify(mediaContentAccessService, never()).requireTokenVideoAccess(any(), any());
    }

    @Test
    void doesNotAutoTriggerTranscodeWhenDisabled() {
        TransactionStatus txStatus = new SimpleTransactionStatus();
        when(transactionManager.getTransaction(any())).thenReturn(txStatus);

        MediaVideoItem movie = new MediaVideoItem();
        movie.setId(MOVIE_ID);
        movie.setOwnerUserId(OWNER_ID);
        movie.setFileNodeId(FILE_ID);
        movie.setContainerFormat("mp4");
        movie.setVideoCodec("h264");
        movie.setAudioCodec("aac");
        movie.setMetadataStatus("MATCHED");

        when(mediaContentAccessService.requireReadableVideo(OWNER_ID, MOVIE_ID)).thenReturn(movie);
        when(mediaPlaybackTokenService.issue(OWNER_ID, MOVIE_ID)).thenReturn(
                new MediaPlaybackTokenService.IssuedMediaToken(
                        "media-token",
                        Instant.parse("2026-05-21T11:00:00Z")
                )
        );
        when(progressService.find(OWNER_ID, MediaPlaybackType.VIDEO, MOVIE_ID.toString()))
                .thenReturn(Optional.empty());
        when(subtitleTrackRepository.findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(OWNER_ID, MOVIE_ID))
                .thenReturn(List.of());
        when(fileQueryService.createDownloadUrl(REQUESTER, FILE_ID)).thenReturn(new FileDownloadUrlDto(
                FILE_ID,
                "movie.mp4",
                "http://localhost:9000/movie.mp4",
                Instant.parse("2026-05-21T11:00:00Z")
        ));
        when(mediaRuntimeConfigService.transcodeEnabled()).thenReturn(false);

        playbackService.playbackPlan(REQUESTER, MOVIE_ID);

        verify(movieTaskService, never()).createTranscodeTask(any(), any(), anyBoolean());
    }

    /**
     * 字幕流式写出不许再回到事务里：内嵌字幕未提取过时要现场跑 ffmpeg，
     * {@code VideoTranscodeService} 对 ffmpeg 的超时上限是 180 分钟，
     * 只读事务会在整段时间里占住一个连接池连接，并发几条即耗尽连接池。
     */
    @Test
    void subtitleStreamingMethodsAreNotTransactional() throws Exception {
        Method direct = MoviePlaybackService.class.getMethod(
                "writeSubtitleContent", UUID.class, UUID.class, java.io.OutputStream.class);
        Method byToken = MoviePlaybackService.class.getMethod(
                "writeSubtitleContentByToken",
                String.class,
                UUID.class,
                UUID.class,
                java.io.OutputStream.class);

        assertThat(direct.isAnnotationPresent(Transactional.class)).isFalse();
        assertThat(byToken.isAnnotationPresent(Transactional.class)).isFalse();
    }

    @Test
    void ffprobeCompoundMp4ContainerPlaysDirectInsteadOfTranscoding() {
        stubTransaction();
        MediaVideoItem movie = new MediaVideoItem();
        movie.setId(MOVIE_ID);
        movie.setOwnerUserId(OWNER_ID);
        movie.setFileNodeId(FILE_ID);
        movie.setContainerFormat("mov,mp4,m4a,3gp,3g2,mj2");
        movie.setVideoCodec("h264");
        movie.setAudioCodec("aac");
        movie.setDurationSeconds(5420);
        movie.setMetadataStatus("MATCHED");

        when(mediaContentAccessService.requireReadableVideo(OWNER_ID, MOVIE_ID)).thenReturn(movie);
        when(mediaPlaybackTokenService.issue(OWNER_ID, MOVIE_ID)).thenReturn(
                new MediaPlaybackTokenService.IssuedMediaToken(
                        "media-token",
                        Instant.parse("2026-05-21T11:00:00Z")
                )
        );
        when(progressService.find(OWNER_ID, MediaPlaybackType.VIDEO, MOVIE_ID.toString()))
                .thenReturn(Optional.empty());
        when(subtitleTrackRepository.findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(OWNER_ID, MOVIE_ID))
                .thenReturn(List.of());
        when(fileQueryService.createDownloadUrl(REQUESTER, FILE_ID)).thenReturn(new FileDownloadUrlDto(
                FILE_ID, "movie.mp4", "http://localhost:9000/movie.mp4", Instant.parse("2026-05-21T11:00:00Z")
        ));
        when(mediaRuntimeConfigService.transcodeEnabled()).thenReturn(true);

        var plan = playbackService.playbackPlan(REQUESTER, MOVIE_ID);

        assertThat(plan.mode()).isEqualTo("DIRECT_PLAY");
        assertThat(plan.durationSeconds()).isEqualTo(5420L);
        verify(movieTaskService, never()).createTranscodeTask(any(), any(), anyBoolean());
    }
}
