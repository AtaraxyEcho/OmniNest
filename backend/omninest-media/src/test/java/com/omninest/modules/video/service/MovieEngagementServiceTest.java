package com.omninest.modules.video.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.media.domain.MediaPlaybackProgress;
import com.omninest.modules.media.domain.MediaPlaybackType;
import com.omninest.modules.media.service.MediaPlaybackCleanupService;
import com.omninest.modules.media.service.MediaPlaybackProgressService;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.dto.MovieDtos.MovieSeriesWatchedStateDto;
import com.omninest.modules.video.repository.MediaSeriesFavoriteRepository;
import com.omninest.modules.video.repository.MediaVideoCollectionItemRepository;
import com.omninest.modules.video.repository.MediaVideoCollectionRepository;
import com.omninest.modules.video.repository.MediaVideoFavoriteRepository;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import com.omninest.modules.video.repository.MediaWatchHistoryRepository;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class MovieEngagementServiceTest {
    private static final UUID USER_ID = UUID.fromString("10000000-0000-0000-0000-000000000010");
    private static final UUID SERIES_ID = UUID.fromString("20000000-0000-0000-0000-000000000020");

    private MediaVideoItemRepository videoItemRepository;
    private MediaWatchHistoryRepository historyRepository;
    private MediaSyncEventService syncEventService;
    private MediaLibraryAccessService mediaLibraryAccessService;
    private MediaContentAccessService mediaContentAccessService;
    private ReadThroughCache readThroughCache;
    private MediaPlaybackProgressService progressService;
    private MediaPlaybackCleanupService playbackCleanupService;
    private MovieEngagementService service;

    @BeforeEach
    void setUp() {
        videoItemRepository = mock(MediaVideoItemRepository.class);
        historyRepository = mock(MediaWatchHistoryRepository.class);
        syncEventService = mock(MediaSyncEventService.class);
        mediaLibraryAccessService = mock(MediaLibraryAccessService.class);
        mediaContentAccessService = mock(MediaContentAccessService.class);
        readThroughCache = mock(ReadThroughCache.class);
        progressService = mock(MediaPlaybackProgressService.class);
        playbackCleanupService = mock(MediaPlaybackCleanupService.class);
        when(progressService.save(any(), any(), any(), any(Long.class), any(Long.class), any(Boolean.class), any(), any()))
                .thenAnswer(inv -> {
                    MediaPlaybackProgress p = new MediaPlaybackProgress();
                    p.setPositionSeconds(inv.getArgument(3));
                    p.setDurationSeconds(inv.getArgument(4));
                    p.setCompleted(inv.getArgument(5));
                    return p;
                });
        service = new MovieEngagementService(
                videoItemRepository,
                mock(MediaVideoFavoriteRepository.class),
                mock(MediaSeriesFavoriteRepository.class),
                historyRepository,
                mock(MediaVideoCollectionRepository.class),
                mock(MediaVideoCollectionItemRepository.class),
                mock(VideoItemDtoConverter.class),
                syncEventService,
                mediaLibraryAccessService,
                mediaContentAccessService,
                mock(FileQueryService.class),
                readThroughCache,
                progressService,
                playbackCleanupService
        );
        when(mediaLibraryAccessService.visibilityScope(USER_ID))
                .thenReturn(new MediaLibraryAccessService.MediaVisibilityScope(USER_ID, Set.of(), true));
    }

    @Test
    void marksEntireSeriesWatchedInSingleBatch() {
        MediaVideoItem ep1 = episode(UUID.randomUUID(), 1, 1, 1440);
        MediaVideoItem ep2 = episode(UUID.randomUUID(), 1, 2, null);
        when(videoItemRepository.findReadableBySeriesId(
                eq(USER_ID), eq(true), eq(SpaceType.SHARED), any(), eq(SERIES_ID)))
                .thenReturn(List.of(ep1, ep2));

        MovieSeriesWatchedStateDto result = service.setSeriesWatched(USER_ID, SERIES_ID, null, true);

        assertThat(result.seriesId()).isEqualTo(SERIES_ID);
        assertThat(result.seasonNumber()).isNull();
        assertThat(result.watched()).isTrue();
        assertThat(result.updatedCount()).isEqualTo(2);
        verify(mediaContentAccessService).requireReadableSeries(USER_ID, SERIES_ID);
        verify(progressService).save(
                eq(USER_ID), eq(MediaPlaybackType.VIDEO), eq(ep1.getId().toString()),
                eq(1440L), eq(1440L), eq(true), isNull(), isNull());
        verify(progressService).save(
                eq(USER_ID), eq(MediaPlaybackType.VIDEO), eq(ep2.getId().toString()),
                eq(0L), eq(0L), eq(true), isNull(), isNull());
        verify(historyRepository).upsertWatched(
                any(UUID.class), eq(USER_ID), eq(ep1.getId()), eq(1440L), eq(1440L), eq(true), any(Instant.class));
        verify(historyRepository).upsertWatched(
                any(UUID.class), eq(USER_ID), eq(ep2.getId()), eq(0L), eq(0L), eq(true), any(Instant.class));
        verify(readThroughCache).invalidate("omninest:dashboard:video:" + USER_ID);
    }

    @Test
    void marksSingleSeasonUnwatchedClearsProgressAndHistoryInsteadOfWritingIncomplete() {
        MediaVideoItem ep1 = episode(UUID.randomUUID(), 2, 1, 2700);
        when(videoItemRepository.findReadableBySeriesIdAndSeasonNumber(
                eq(USER_ID), eq(true), eq(SpaceType.SHARED), any(), eq(SERIES_ID), eq(2)))
                .thenReturn(List.of(ep1));

        MovieSeriesWatchedStateDto result = service.setSeriesWatched(USER_ID, SERIES_ID, 2, false);

        assertThat(result.seasonNumber()).isEqualTo(2);
        assertThat(result.watched()).isFalse();
        assertThat(result.updatedCount()).isEqualTo(1);
        verify(playbackCleanupService).deleteOwned(
                eq(USER_ID), eq(MediaPlaybackType.VIDEO), eq(List.of(ep1.getId().toString())));
        verify(historyRepository).deleteByOwnerUserIdAndVideoItemIdIn(
                eq(USER_ID), eq(List.of(ep1.getId())));
    }

    private static MediaVideoItem episode(
            UUID id,
            int season,
            int episode,
            Integer durationSeconds
    ) {
        MediaVideoItem item = new MediaVideoItem();
        item.setId(id);
        item.setSeriesId(SERIES_ID);
        item.setSeasonNumber(season);
        item.setEpisodeNumber(episode);
        item.setDurationSeconds(durationSeconds);
        return item;
    }
}
