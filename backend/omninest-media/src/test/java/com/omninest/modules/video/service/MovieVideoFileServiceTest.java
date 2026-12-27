package com.omninest.modules.video.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.dto.MovieDtos.MovieVideoFileDto;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/**
 * 视频文件清单与默认播放版本持久化测试。
 *
 * @author OmniNest
 */
class MovieVideoFileServiceTest {

    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID OTHER_USER_ID = UUID.fromString("10000000-0000-0000-0000-000000000002");
    private static final UUID MOVIE_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID VERSION_1080 = UUID.fromString("30000000-0000-0000-0000-000000000001");
    private static final UUID VERSION_4K = UUID.fromString("30000000-0000-0000-0000-000000000002");
    private static final UUID FILE_1080 = UUID.fromString("40000000-0000-0000-0000-000000000001");
    private static final UUID FILE_4K = UUID.fromString("40000000-0000-0000-0000-000000000002");

    private final MediaVideoItemRepository videoItemRepository = mock(MediaVideoItemRepository.class);
    private final MediaContentAccessService mediaContentAccessService = mock(MediaContentAccessService.class);
    private final MediaLibraryAccessService mediaLibraryAccessService = mock(MediaLibraryAccessService.class);
    private final FileMetadataQueryService fileMetadataQueryService = mock(FileMetadataQueryService.class);

    private final MovieVideoFileService service = new MovieVideoFileService(
            videoItemRepository,
            mediaContentAccessService,
            mediaLibraryAccessService,
            fileMetadataQueryService
    );

    @Test
    void setDefaultVersionFlipsSiblingFlagsAndReturnsSortedFiles() {
        MediaVideoItem item1080 = originalItem(VERSION_1080, FILE_1080, "1080p", true);
        MediaVideoItem item4k = originalItem(VERSION_4K, FILE_4K, "4K HDR", false);
        when(mediaContentAccessService.requireReadableVideo(OWNER_ID, VERSION_4K)).thenReturn(item4k);
        when(mediaContentAccessService.findReadableVideo(OWNER_ID, VERSION_1080)).thenReturn(Optional.of(item1080));
        when(mediaContentAccessService.findReadableVideo(OWNER_ID, VERSION_4K)).thenReturn(Optional.of(item4k));
        when(videoItemRepository.findOriginalsByOwnerUserIdAndMovieId(OWNER_ID, MOVIE_ID))
                .thenReturn(List.of(item1080, item4k));
        when(videoItemRepository.findReadableDerivedVersionsBySources(any(), anyList()))
                .thenReturn(List.of());
        FileDescriptor desc1080 = descriptor(FILE_1080, "Movie.1080p.mkv", 4_000_000_000L);
        FileDescriptor desc4k = descriptor(FILE_4K, "Movie.4K.mkv", 18_000_000_000L);
        when(fileMetadataQueryService.findByIdIn(anyList())).thenReturn(Map.of(
                FILE_1080, desc1080,
                FILE_4K, desc4k
        ));

        List<MovieVideoFileDto> result = service.setDefaultVersion(OWNER_ID, VERSION_4K);

        assertThat(item1080.isDefaultVersion()).isFalse();
        assertThat(item4k.isDefaultVersion()).isTrue();
        verify(videoItemRepository).saveAll(List.of(item1080, item4k));
        assertThat(result).hasSize(2);
        assertThat(result.get(0).videoItemId()).isEqualTo(VERSION_4K);
        assertThat(result.get(0).primary()).isTrue();
        assertThat(result.get(1).videoItemId()).isEqualTo(VERSION_1080);
        assertThat(result.get(1).primary()).isFalse();
    }

    @Test
    void setDefaultVersionRejectsDerivedTranscodeCopy() {
        MediaVideoItem derived = originalItem(VERSION_4K, FILE_4K, "720p", false);
        derived.setSourceVideoItemId(VERSION_1080);
        when(mediaContentAccessService.requireReadableVideo(OWNER_ID, VERSION_4K)).thenReturn(derived);

        assertThatThrownBy(() -> service.setDefaultVersion(OWNER_ID, VERSION_4K))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.PARAM_ERROR);
        verify(videoItemRepository, never()).saveAll(anyList());
    }

    @Test
    void setDefaultVersionRejectsUnauthorizedNonOwner() {
        MediaVideoItem item4k = originalItem(VERSION_4K, FILE_4K, "4K HDR", false);
        when(mediaContentAccessService.requireReadableVideo(OTHER_USER_ID, VERSION_4K)).thenReturn(item4k);
        when(mediaLibraryAccessService.canManageLibraries(OTHER_USER_ID)).thenReturn(false);

        assertThatThrownBy(() -> service.setDefaultVersion(OTHER_USER_ID, VERSION_4K))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FORBIDDEN);
        verify(videoItemRepository, never()).saveAll(anyList());
    }

    private MediaVideoItem originalItem(UUID id, UUID fileNodeId, String label, boolean isDefault) {
        MediaVideoItem item = new MediaVideoItem();
        item.setId(id);
        item.setOwnerUserId(OWNER_ID);
        item.setMovieId(MOVIE_ID);
        item.setFileNodeId(fileNodeId);
        item.setVersionLabel(label);
        item.setDefaultVersion(isDefault);
        item.setVideoCodec("hevc");
        item.setAudioCodec("aac");
        item.setContainerFormat("mkv");
        item.setResolutionWidth(3840);
        item.setResolutionHeight(2160);
        return item;
    }

    private FileDescriptor descriptor(UUID fileId, String name, long sizeBytes) {
        FileDescriptor mockDescriptor = mock(FileDescriptor.class);
        when(mockDescriptor.id()).thenReturn(fileId);
        when(mockDescriptor.name()).thenReturn(name);
        when(mockDescriptor.sizeBytes()).thenReturn(sizeBytes);
        when(mockDescriptor.mimeType()).thenReturn("video/x-matroska");
        when(mockDescriptor.deleted()).thenReturn(false);
        return mockDescriptor;
    }
}
