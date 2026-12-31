package com.omninest.modules.photos.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.omninest.common.processing.TempStagingPort;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.photos.config.PhotoMediaLimitsProperties;
import com.omninest.modules.video.service.WebpThumbnailEncoder;
import java.awt.image.BufferedImage;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * 照片缩略图文件化处理测试。
 *
 * @author OmniNest
 */
class PhotoThumbnailServiceTest {

    private final DerivedAssetStorageService storageService = mock(DerivedAssetStorageService.class);
    private final FileLifecycleGuard fileLifecycleGuard = mock(FileLifecycleGuard.class);
    private final PhotoFileDetector fileDetector = new PhotoFileDetector();
    private final PhotoInputGuard inputGuard = new PhotoInputGuard(new PhotoMediaLimitsProperties());
    private final TempStagingPort tempStagingPort = mock(TempStagingPort.class);
    private final PhotoSourceFileService sourceFileService = new PhotoSourceFileService(
            mock(FileQueryService.class),
            fileDetector,
            inputGuard,
            tempStagingPort
    );

    @BeforeEach
    void stubTempStaging() {
        when(tempStagingPort.createTempFile(anyString(), anyString(), anyString()))
                .thenAnswer(invocation -> Files.createTempFile(
                        invocation.getArgument(1), invocation.getArgument(2)));
        doAnswer(invocation -> {
            final Path path = invocation.getArgument(0);
            if (path != null) {
                Files.deleteIfExists(path);
            }
            return null;
        }).when(tempStagingPort).deleteQuietly(any());
    }
    private final PhotoThumbnailService service = new PhotoThumbnailService(
            storageService,
            fileLifecycleGuard,
            sourceFileService,
            inputGuard,
            tempStagingPort
    );

    @Test
    void hasStoredThumbnailDelegatesPhysicalAvailabilityCheck() {
        UUID ownerUserId = UUID.randomUUID();
        UUID fileNodeId = UUID.randomUUID();
        when(storageService.isAvailable(
                eq(ownerUserId),
                eq("PHOTO_ITEM"),
                eq(fileNodeId),
                eq("POSTER"),
                anyString()
        )).thenReturn(true);

        boolean available = service.hasStoredThumbnail(ownerUserId, fileNodeId);

        assertThat(available).isTrue();
        verify(storageService).isAvailable(
                eq(ownerUserId),
                eq("PHOTO_ITEM"),
                eq(fileNodeId),
                eq("POSTER"),
                anyString()
        );
    }

    @Test
    void generateAndStoreUsesTemporaryOutputFileAndDeletesItAfterStorage() throws Exception {
        UUID ownerUserId = UUID.randomUUID();
        UUID fileNodeId = UUID.randomUUID();
        UUID thumbnailId = UUID.randomUUID();
        when(fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)).thenReturn(true);
        Path source = createImage("png");
        AtomicReference<Path> storedPath = new AtomicReference<>();
        when(storageService.store(
                eq(ownerUserId),
                anyString(),
                eq(fileNodeId),
                anyString(),
                anyString(),
                anyString(),
                any(Path.class)
        )).thenAnswer(invocation -> {
            Path output = invocation.getArgument(6);
            storedPath.set(output);
            assertThat(output).exists();
            assertThat(Files.size(output)).isPositive();
            return thumbnailId;
        });

        try {
            UUID result = service.generateAndStoreFile(ownerUserId, fileNodeId, source, "photo.png");

            assertThat(result).isEqualTo(thumbnailId);
            assertThat(storedPath.get()).doesNotExist();
        } finally {
            Files.deleteIfExists(source);
        }
    }

    @Test
    void generateAndStoreTrustsContentMagicOverExtensionMismatch() throws Exception {
        // 扩展名与内容不符时以魔数为准继续生成封面，避免僵尸占位条目。
        UUID ownerUserId = UUID.randomUUID();
        UUID fileNodeId = UUID.randomUUID();
        UUID thumbnailId = UUID.randomUUID();
        when(fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)).thenReturn(true);
        when(storageService.store(any(), any(), any(), any(), any(), any(), any(Path.class)))
                .thenReturn(thumbnailId);
        Path source = createImage("png");
        try {
            UUID result = service.generateAndStoreFile(
                    ownerUserId,
                    fileNodeId,
                    source,
                    "photo.jpg"
            );

            assertThat(result).isEqualTo(thumbnailId);
            verify(storageService).store(any(), any(), any(), any(), any(), any(), any(Path.class));
        } finally {
            Files.deleteIfExists(source);
        }
    }

    @Test
    void generateAndStoreRejectsUnknownContentBeforeStorage() throws Exception {
        UUID ownerUserId = UUID.randomUUID();
        UUID fileNodeId = UUID.randomUUID();
        when(fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)).thenReturn(true);
        Path source = Files.createTempFile("omninest-thumb-test-", ".jpg");
        Files.write(source, new byte[]{0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07});
        try {
            UUID result = service.generateAndStoreFile(
                    ownerUserId,
                    fileNodeId,
                    source,
                    "photo.jpg"
            );

            assertThat(result).isNull();
            verifyNoInteractions(storageService);
        } finally {
            Files.deleteIfExists(source);
        }
    }

    @Test
    void generateAndStoreDecodesLargeImageWithinThumbnailBounds() throws Exception {
        UUID ownerUserId = UUID.randomUUID();
        UUID fileNodeId = UUID.randomUUID();
        UUID thumbnailId = UUID.randomUUID();
        when(fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)).thenReturn(true);
        Path source = createImage(4096, 4096, "jpg");
        AtomicReference<Path> storedPath = new AtomicReference<>();
        AtomicReference<BufferedImage> storedGridThumb = new AtomicReference<>();
        when(storageService.store(
                eq(ownerUserId),
                anyString(),
                eq(fileNodeId),
                anyString(),
                anyString(),
                anyString(),
                any(Path.class)
        )).thenAnswer(invocation -> {
            Path output = invocation.getArgument(6);
            storedPath.set(output);
            BufferedImage thumbnail = ImageIO.read(output.toFile());
            assertThat(thumbnail).isNotNull();
            assertThat(thumbnail.getWidth()).isLessThanOrEqualTo(1024);
            assertThat(thumbnail.getHeight()).isLessThanOrEqualTo(1024);
            return thumbnailId;
        });
        when(storageService.store(
                eq(ownerUserId),
                eq("PHOTO_ITEM"),
                eq(fileNodeId),
                eq("POSTER"),
                eq(PhotoThumbnailService.GRID_THUMB_FILE_NAME),
                eq("image/jpeg"),
                any(InputStream.class)
        )).thenAnswer(invocation -> {
            InputStream stream = invocation.getArgument(6);
            storedGridThumb.set(ImageIO.read(stream));
            return UUID.randomUUID();
        });

        try {
            UUID result = service.generateAndStoreFile(ownerUserId, fileNodeId, source, "large.jpg");

            assertThat(result).isEqualTo(thumbnailId);
            assertThat(storedPath.get()).doesNotExist();
            assertThat(storedGridThumb.get()).isNotNull();
            assertThat(storedGridThumb.get().getWidth()).isLessThanOrEqualTo(360);
            assertThat(storedGridThumb.get().getHeight()).isLessThanOrEqualTo(360);
        } finally {
            Files.deleteIfExists(source);
        }
    }

    @Test
    void generateAndStoreUsesWebpSubprocessEncoderWhenAvailableAndCleansIntermediateFiles() throws Exception {
        WebpThumbnailEncoder webpEncoder = mock(WebpThumbnailEncoder.class);
        when(webpEncoder.isAvailable()).thenReturn(true);
        PhotoThumbnailService webpService = new PhotoThumbnailService(
                storageService,
                fileLifecycleGuard,
                sourceFileService,
                inputGuard,
                tempStagingPort,
                webpEncoder
        );
        UUID ownerUserId = UUID.randomUUID();
        UUID fileNodeId = UUID.randomUUID();
        UUID thumbnailId = UUID.randomUUID();
        when(fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)).thenReturn(true);
        Path source = createImage("png");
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
        when(storageService.store(
                eq(ownerUserId),
                eq("PHOTO_ITEM"),
                eq(fileNodeId),
                eq("POSTER"),
                eq("thumb.webp"),
                eq("image/webp"),
                any(Path.class)
        )).thenReturn(thumbnailId);

        try {
            UUID result = webpService.generateAndStoreFile(ownerUserId, fileNodeId, source, "photo.png");

            assertThat(result).isEqualTo(thumbnailId);
            assertThat(intermediatePng.get()).doesNotExist();
            assertThat(webpOutput.get()).doesNotExist();
            verify(storageService).store(
                    eq(ownerUserId),
                    eq("PHOTO_ITEM"),
                    eq(fileNodeId),
                    eq("POSTER"),
                    eq("thumb.webp"),
                    eq("image/webp"),
                    any(Path.class)
            );
        } finally {
            Files.deleteIfExists(source);
        }
    }

    @Test
    void generateAndStoreFallsBackToJpegWhenWebpSubprocessFails() throws Exception {
        WebpThumbnailEncoder webpEncoder = mock(WebpThumbnailEncoder.class);
        when(webpEncoder.isAvailable()).thenReturn(true);
        when(webpEncoder.encode(any(Path.class), any(Path.class), eq(82))).thenReturn(false);
        PhotoThumbnailService webpService = new PhotoThumbnailService(
                storageService,
                fileLifecycleGuard,
                sourceFileService,
                inputGuard,
                tempStagingPort,
                webpEncoder
        );
        UUID ownerUserId = UUID.randomUUID();
        UUID fileNodeId = UUID.randomUUID();
        UUID thumbnailId = UUID.randomUUID();
        when(fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)).thenReturn(true);
        Path source = createImage("png");
        when(storageService.store(
                eq(ownerUserId),
                eq("PHOTO_ITEM"),
                eq(fileNodeId),
                eq("POSTER"),
                eq("thumb.jpg"),
                eq("image/jpeg"),
                any(Path.class)
        )).thenReturn(thumbnailId);

        try {
            UUID result = webpService.generateAndStoreFile(ownerUserId, fileNodeId, source, "photo.png");

            assertThat(result).isEqualTo(thumbnailId);
            verify(storageService).store(
                    eq(ownerUserId),
                    eq("PHOTO_ITEM"),
                    eq(fileNodeId),
                    eq("POSTER"),
                    eq("thumb.jpg"),
                    eq("image/jpeg"),
                    any(Path.class)
            );
        } finally {
            Files.deleteIfExists(source);
        }
    }

    @Test
    void generateAndStoreHandlesMinimum1x1Image() throws Exception {
        UUID ownerUserId = UUID.randomUUID();
        UUID fileNodeId = UUID.randomUUID();
        UUID thumbnailId = UUID.randomUUID();
        when(fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)).thenReturn(true);
        when(storageService.store(any(), any(), any(), any(), any(), any(), any(Path.class)))
                .thenReturn(thumbnailId);

        Path tinySource = createImage(1, 1, "png");
        try {
            UUID result = service.generateAndStoreFile(ownerUserId, fileNodeId, tinySource, "pixel.png");

            assertThat(result).isEqualTo(thumbnailId);
        } finally {
            Files.deleteIfExists(tinySource);
        }
    }

    private Path createImage(String format) throws Exception {
        return createImage(24, 16, format);
    }

    private Path createImage(int width, int height, String format) throws Exception {
        Path source = Files.createTempFile("omninest-thumbnail-test-", "." + format);
        BufferedImage image = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
        ImageIO.write(image, format, source.toFile());
        return source;
    }
}
