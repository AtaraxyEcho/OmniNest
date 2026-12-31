package com.omninest.modules.photos.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.photos.domain.PhotoItem;
import com.omninest.modules.photos.repository.PhotoItemRepository;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.util.Optional;
import java.util.UUID;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

class PhotoGridThumbnailServiceTest {

    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID PHOTO_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID SOURCE_FILE_ID = UUID.fromString("30000000-0000-0000-0000-000000000001");
    private static final UUID COVER_FILE_ID = UUID.fromString("40000000-0000-0000-0000-000000000001");
    private static final UUID GRID_FILE_ID = UUID.fromString("50000000-0000-0000-0000-000000000001");

    private final PhotoItemRepository photoItemRepository = mock(PhotoItemRepository.class);
    private final DerivedAssetStorageService derivedAssetStorageService = mock(DerivedAssetStorageService.class);
    private final FileQueryService fileQueryService = mock(FileQueryService.class);
    private final FileMetadataQueryService fileMetadataQueryService = mock(FileMetadataQueryService.class);
    private final FileLifecycleGuard fileLifecycleGuard = mock(FileLifecycleGuard.class);

    private final PhotoGridThumbnailService service = new PhotoGridThumbnailService(
            photoItemRepository,
            derivedAssetStorageService,
            fileQueryService,
            fileMetadataQueryService,
            fileLifecycleGuard
    );

    @Test
    void derives360pxJpegOnFirstRequestAndCachesSubsequentLookups() throws Exception {
        PhotoItem photo = photoItem();
        byte[] sourceJpeg = jpegBytes(1024, 768);
        when(photoItemRepository.findByOwnerUserIdAndId(OWNER_ID, PHOTO_ID))
                .thenReturn(Optional.of(photo));
        when(derivedAssetStorageService.findRegisteredFileNodeId(
                OWNER_ID, "PHOTO_ITEM", SOURCE_FILE_ID, "POSTER", PhotoThumbnailService.GRID_THUMB_FILE_NAME))
                .thenReturn(Optional.empty());
        when(fileLifecycleGuard.isOwnedProcessable(OWNER_ID, SOURCE_FILE_ID)).thenReturn(true);
        when(fileMetadataQueryService.findById(COVER_FILE_ID))
                .thenReturn(Optional.of(descriptor(COVER_FILE_ID, "image/jpeg", sourceJpeg.length)));
        when(fileQueryService.openOwnedFileContent(OWNER_ID, COVER_FILE_ID))
                .thenReturn(new FileContentStream(
                        new ByteArrayInputStream(sourceJpeg), "thumb.jpg", sourceJpeg.length, "image/jpeg"));
        when(derivedAssetStorageService.store(
                eq(OWNER_ID),
                eq("PHOTO_ITEM"),
                eq(SOURCE_FILE_ID),
                eq("POSTER"),
                eq(PhotoThumbnailService.GRID_THUMB_FILE_NAME),
                eq("image/jpeg"),
                any(InputStream.class)
        )).thenAnswer(invocation -> {
            InputStream in = invocation.getArgument(6);
            BufferedImage resized = ImageIO.read(in);
            assertThat(resized.getWidth()).isEqualTo(360);
            assertThat(resized.getHeight()).isEqualTo(270);
            return GRID_FILE_ID;
        });
        when(fileMetadataQueryService.findById(GRID_FILE_ID))
                .thenReturn(Optional.of(descriptor(GRID_FILE_ID, "image/jpeg", 9216L)));

        var first = service.prepareGridThumbnail(OWNER_ID, PHOTO_ID);
        var second = service.prepareGridThumbnail(OWNER_ID, PHOTO_ID);

        assertThat(first.fileId()).isEqualTo(GRID_FILE_ID);
        assertThat(first.freshness()).isEqualTo(PhotoGridThumbnailService.Freshness.DERIVED);
        assertThat(second.fileId()).isEqualTo(GRID_FILE_ID);
        assertThat(second.freshness()).isEqualTo(PhotoGridThumbnailService.Freshness.DERIVED);
        verify(derivedAssetStorageService, times(1)).findRegisteredFileNodeId(
                OWNER_ID, "PHOTO_ITEM", SOURCE_FILE_ID, "POSTER", PhotoThumbnailService.GRID_THUMB_FILE_NAME);
        verify(fileQueryService, times(1)).openOwnedFileContent(OWNER_ID, COVER_FILE_ID);
    }

    @Test
    void returnsRegisteredGridThumbnailWithoutOpeningSourceImage() {
        PhotoItem photo = photoItem();
        when(photoItemRepository.findByOwnerUserIdAndId(OWNER_ID, PHOTO_ID))
                .thenReturn(Optional.of(photo));
        when(derivedAssetStorageService.findRegisteredFileNodeId(
                OWNER_ID, "PHOTO_ITEM", SOURCE_FILE_ID, "POSTER", PhotoThumbnailService.GRID_THUMB_FILE_NAME))
                .thenReturn(Optional.of(GRID_FILE_ID));
        when(fileMetadataQueryService.findById(GRID_FILE_ID))
                .thenReturn(Optional.of(descriptor(GRID_FILE_ID, "image/jpeg", 8192L)));

        var result = service.prepareGridThumbnail(OWNER_ID, PHOTO_ID);

        assertThat(result.fileId()).isEqualTo(GRID_FILE_ID);
        assertThat(result.freshness()).isEqualTo(PhotoGridThumbnailService.Freshness.DERIVED);
        verify(fileQueryService, never()).openOwnedFileContent(any(), any());
    }

    @Test
    void fallsBackToCoverWhenSourceIsAlreadySmall() throws Exception {
        PhotoItem photo = photoItem();
        byte[] smallJpeg = jpegBytes(320, 240);
        when(photoItemRepository.findByOwnerUserIdAndId(OWNER_ID, PHOTO_ID))
                .thenReturn(Optional.of(photo));
        when(derivedAssetStorageService.findRegisteredFileNodeId(
                OWNER_ID, "PHOTO_ITEM", SOURCE_FILE_ID, "POSTER", PhotoThumbnailService.GRID_THUMB_FILE_NAME))
                .thenReturn(Optional.empty());
        when(fileLifecycleGuard.isOwnedProcessable(OWNER_ID, SOURCE_FILE_ID)).thenReturn(true);
        when(fileMetadataQueryService.findById(COVER_FILE_ID))
                .thenReturn(Optional.of(descriptor(COVER_FILE_ID, "image/jpeg", smallJpeg.length)));
        when(fileQueryService.openOwnedFileContent(OWNER_ID, COVER_FILE_ID))
                .thenReturn(new FileContentStream(
                        new ByteArrayInputStream(smallJpeg), "thumb.jpg", smallJpeg.length, "image/jpeg"));

        var result = service.prepareGridThumbnail(OWNER_ID, PHOTO_ID);

        assertThat(result.fileId()).isEqualTo(COVER_FILE_ID);
        assertThat(result.freshness()).isEqualTo(PhotoGridThumbnailService.Freshness.STABLE_FALLBACK);
        ArgumentCaptor<InputStream> ignored = ArgumentCaptor.forClass(InputStream.class);
        verify(derivedAssetStorageService, never()).store(any(), any(), any(), any(), any(), any(), ignored.capture());
    }

    private PhotoItem photoItem() {
        PhotoItem photo = new PhotoItem();
        photo.setId(PHOTO_ID);
        photo.setOwnerUserId(OWNER_ID);
        photo.setFileNodeId(SOURCE_FILE_ID);
        photo.setCoverFileId(COVER_FILE_ID);
        photo.setTitle("Sunset");
        photo.setFormat("JPG");
        photo.setFileSize(204800L);
        return photo;
    }

    private FileDescriptor descriptor(UUID fileId, String mimeType, long sizeBytes) {
        return new FileDescriptor(
                fileId,
                OWNER_ID,
                null,
                "FILE",
                "thumb.jpg",
                "/thumb.jpg",
                mimeType,
                sizeBytes,
                null,
                "DERIVED",
                false,
                false,
                SpaceType.PERSONAL,
                OWNER_ID,
                null,
                null
        );
    }

    private byte[] jpegBytes(int width, int height) throws Exception {
        BufferedImage img = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        g.setColor(new Color(80, 140, 200));
        g.fillRect(0, 0, width, height);
        g.dispose();
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(img, "jpg", out);
        return out.toByteArray();
    }
}
