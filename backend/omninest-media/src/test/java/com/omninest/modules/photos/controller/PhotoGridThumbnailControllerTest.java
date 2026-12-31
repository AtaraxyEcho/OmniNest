package com.omninest.modules.photos.controller;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static org.mockito.Mockito.when;

import com.omninest.common.security.CurrentUserContext;
import com.omninest.modules.photos.service.PhotoGridThumbnailService;
import java.io.ByteArrayOutputStream;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

/**
 * 照片墙网格 360px 微缩图控制器单测：校验 ETag/304 协商缓存与分级 Cache-Control。
 */
@ExtendWith(MockitoExtension.class)
class PhotoGridThumbnailControllerTest {

    @Mock
    private CurrentUserContext currentUserContext;

    @Mock
    private PhotoGridThumbnailService gridThumbnailService;

    @Test
    void returns304WithoutStreamingWhenIfNoneMatchMatchesStrongOrWeakEtag() {
        UUID userId = UUID.randomUUID();
        UUID photoId = UUID.randomUUID();
        UUID fileId = UUID.randomUUID();
        PhotoGridThumbnailService.GridThumbnailStream stream =
                new PhotoGridThumbnailService.GridThumbnailStream(
                        userId,
                        fileId,
                        "image/jpeg",
                        12345L,
                        PhotoGridThumbnailService.Freshness.DERIVED
                );
        when(currentUserContext.requireCurrentUserId()).thenReturn(userId);
        when(gridThumbnailService.prepareGridThumbnail(userId, photoId)).thenReturn(stream);

        PhotoGridThumbnailController controller =
                new PhotoGridThumbnailController(currentUserContext, gridThumbnailService);

        String expectedEtag = "\"photo-grid-" + fileId + "-12345-DERIVED\"";
        ResponseEntity<StreamingResponseBody> response =
                controller.downloadGridThumbnail(photoId, "W/" + expectedEtag);

        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.NOT_MODIFIED);
        assertThat(response.getHeaders().getETag()).isEqualTo(expectedEtag);
        assertThat(response.getHeaders().getFirst(HttpHeaders.CACHE_CONTROL))
                .isEqualTo("private, max-age=2592000, immutable");
        assertThat(response.getHeaders().getFirst("X-Content-Type-Options")).isEqualTo("nosniff");
        assertThat(response.getBody()).isNull();
        verify(gridThumbnailService).prepareGridThumbnail(userId, photoId);
        verifyNoMoreInteractions(gridThumbnailService);
    }

    @Test
    void streamsDerivedThumbnailWithImmutableCacheAndShortFallbackHeaderWhenBusy() throws Exception {
        UUID userId = UUID.randomUUID();
        UUID photoId = UUID.randomUUID();
        UUID derivedFileId = UUID.randomUUID();
        UUID fallbackFileId = UUID.randomUUID();
        PhotoGridThumbnailService.GridThumbnailStream derived =
                new PhotoGridThumbnailService.GridThumbnailStream(
                        userId,
                        derivedFileId,
                        "image/jpeg",
                        8192L,
                        PhotoGridThumbnailService.Freshness.DERIVED
                );
        PhotoGridThumbnailService.GridThumbnailStream retrySoon =
                new PhotoGridThumbnailService.GridThumbnailStream(
                        userId,
                        fallbackFileId,
                        "image/webp",
                        48000L,
                        PhotoGridThumbnailService.Freshness.RETRY_SOON
                );
        when(currentUserContext.requireCurrentUserId()).thenReturn(userId);
        when(gridThumbnailService.prepareGridThumbnail(userId, photoId))
                .thenReturn(derived, retrySoon);

        PhotoGridThumbnailController controller =
                new PhotoGridThumbnailController(currentUserContext, gridThumbnailService);

        ResponseEntity<StreamingResponseBody> okResponse =
                controller.downloadGridThumbnail(photoId, null);
        assertThat(okResponse.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(okResponse.getHeaders().getFirst(HttpHeaders.CACHE_CONTROL))
                .isEqualTo("private, max-age=2592000, immutable");
        assertThat(okResponse.getHeaders().getContentLength()).isEqualTo(8192L);
        assertThat(okResponse.getBody()).isNotNull();
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        okResponse.getBody().writeTo(out);
        verify(gridThumbnailService).streamGridThumbnail(derived, out);

        ResponseEntity<StreamingResponseBody> busyResponse =
                controller.downloadGridThumbnail(photoId, null);
        assertThat(busyResponse.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(busyResponse.getHeaders().getFirst(HttpHeaders.CACHE_CONTROL))
                .isEqualTo("private, max-age=60");
    }
}
