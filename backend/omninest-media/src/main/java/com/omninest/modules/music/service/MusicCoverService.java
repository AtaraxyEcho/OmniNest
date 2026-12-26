package com.omninest.modules.music.service;
import com.omninest.modules.media.config.MediaProcessingLimitsProperties;

import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.music.dto.MusicDtos.MusicCoverUploadDto;
import com.omninest.modules.music.repository.MusicAlbumRepository;
import com.omninest.modules.music.repository.MusicArtistRepository;
import com.omninest.modules.music.repository.MusicPlaylistRepository;
import com.omninest.modules.music.repository.MusicTrackRepository;
import java.io.BufferedInputStream;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.PushbackInputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.Iterator;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

/**
 * 负责音乐封面的校验、存储、所有权检查和流式读取。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class MusicCoverService {

    /** 内联直出封面的位图白名单：严禁放行 image/svg+xml 等可携带脚本的矢量文档。 */
    private static final Set<String> SAFE_INLINE_IMAGE_MIME_TYPES = Set.of(
            "image/jpeg",
            "image/jpg",
            "image/png",
            "image/webp",
            "image/gif",
            "image/bmp",
            "image/avif",
            "image/x-icon",
            "image/vnd.microsoft.icon"
    );

    private final MediaProcessingLimitsProperties processingLimits;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final FileQueryService fileQueryService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final MusicCoverThumbnailService coverThumbnailService;
    private final SharedSpaceAccessQuery sharedSpaceAccessQuery;
    private final MusicTrackRepository trackRepository;
    private final MusicAlbumRepository albumRepository;
    private final MusicArtistRepository artistRepository;
    private final MusicPlaylistRepository playlistRepository;

    public MusicCoverService(
            MediaProcessingLimitsProperties processingLimits,
            DerivedAssetStorageService derivedAssetStorageService,
            FileQueryService fileQueryService,
            FileLifecycleGuard fileLifecycleGuard,
            FileMetadataQueryService fileMetadataQueryService,
            MusicCoverThumbnailService coverThumbnailService
    ) {
        this(
                processingLimits,
                derivedAssetStorageService,
                fileQueryService,
                fileLifecycleGuard,
                fileMetadataQueryService,
                coverThumbnailService,
                null,
                null,
                null,
                null,
                null
        );
    }

    @Autowired
    public MusicCoverService(
            MediaProcessingLimitsProperties processingLimits,
            DerivedAssetStorageService derivedAssetStorageService,
            FileQueryService fileQueryService,
            FileLifecycleGuard fileLifecycleGuard,
            FileMetadataQueryService fileMetadataQueryService,
            MusicCoverThumbnailService coverThumbnailService,
            SharedSpaceAccessQuery sharedSpaceAccessQuery,
            MusicTrackRepository trackRepository,
            MusicAlbumRepository albumRepository,
            MusicArtistRepository artistRepository,
            MusicPlaylistRepository playlistRepository
    ) {
        this.processingLimits = processingLimits;
        this.derivedAssetStorageService = derivedAssetStorageService;
        this.fileQueryService = fileQueryService;
        this.fileLifecycleGuard = fileLifecycleGuard;
        this.fileMetadataQueryService = fileMetadataQueryService;
        this.coverThumbnailService = coverThumbnailService;
        this.sharedSpaceAccessQuery = sharedSpaceAccessQuery;
        this.trackRepository = trackRepository;
        this.albumRepository = albumRepository;
        this.artistRepository = artistRepository;
        this.playlistRepository = playlistRepository;
    }

    /**
     * 已完成权限校验的封面流式读取描述。
     *
     * @param ownerUserId 所属用户标识
     * @param fileId 封面文件标识
     * @param contentType 响应 MIME 类型
     * @param sizeBytes 响应字节数
     */
    public record CoverStreamDescriptor(
            UUID ownerUserId,
            UUID fileId,
            String contentType,
            long sizeBytes
    ) {
    }

    /**
     * 校验封面可被当前用户读取并返回流式描述。
     *
     * @param ownerUserId 所属用户标识
     * @param fileId 封面文件标识
     * @return 流式读取描述
     */
    public CoverStreamDescriptor prepareCoverStream(UUID ownerUserId, UUID fileId) {
        // 共享空间曲目的封面由文件所有者持有，成员读取时按文件可读权限放行，
        // 不能沿用所有者专属校验，否则列表可见、封面 404。
        FileDescriptor node = fileLifecycleGuard.requireReadable(ownerUserId, fileId);
        String mimeType = node.mimeType();
        String normalizedMime = mimeType == null ? "" : mimeType.trim().toLowerCase(Locale.ROOT);
        int paramSeparator = normalizedMime.indexOf(';');
        if (paramSeparator >= 0) {
            normalizedMime = normalizedMime.substring(0, paramSeparator).trim();
        }
        if (!NodeType.FILE.getValue().equals(node.nodeType())
                || node.sizeBytes() > processingLimits.getMaxStreamCoverBytes()
                || !SAFE_INLINE_IMAGE_MIME_TYPES.contains(normalizedMime)) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "封面文件不存在");
        }
        // 共享空间内无 CAN_DOWNLOAD 的成员不得借封面端点拉取任意非封面共享图片原字节。
        if (node.spaceType() == SpaceType.SHARED
                && !ownerUserId.equals(node.ownerUserId())
                && !DerivedAssetStorageService.SOURCE_TYPE_DERIVED.equals(node.sourceType())
                && sharedSpaceAccessQuery != null
                && !sharedSpaceAccessQuery.canDownload(ownerUserId)
                && !isReferencedAsMusicCover(node.ownerUserId(), fileId)) {
            throw new BusinessException(ErrorCode.DOWNLOAD_PERMISSION_REQUIRED, "无权限下载该共享图片");
        }
        // 描述符携带内容所有者而不是请求者：共享空间成员读封面时，
        // 缩略图派生与缓存登记都必须落在封面原图所属用户命名空间，否则会重复派生。
        return new CoverStreamDescriptor(node.ownerUserId(), fileId, normalizedMime, node.sizeBytes());
    }

    private boolean isReferencedAsMusicCover(UUID coverOwnerId, UUID fileId) {
        if (trackRepository == null || albumRepository == null
                || artistRepository == null || playlistRepository == null) {
            return true;
        }
        List<UUID> ids = List.of(fileId);
        return !trackRepository.findByOwnerUserIdAndCoverFileIdIn(coverOwnerId, ids).isEmpty()
                || !albumRepository.findByOwnerUserIdAndCoverFileIdIn(coverOwnerId, ids).isEmpty()
                || !artistRepository.findByOwnerUserIdAndAvatarFileIdIn(coverOwnerId, ids).isEmpty()
                || !playlistRepository.findByOwnerUserIdAndCoverFileIdIn(coverOwnerId, ids).isEmpty();
    }

    /**
     * 缩略图响应的可缓存程度，决定客户端多久后会再看到真正的缩略图。
     */
    public enum ThumbnailFreshness {
        /** 派生缩略图：路径稳定且内容不变，可长期缓存。 */
        DERIVED,
        /** 回退原图且这张封面不会再有缩略图：按原图节奏缓存，避免反复下载大文件。 */
        STABLE_FALLBACK,
        /** 回退原图且值得重试（并发繁忙或临时失败）：只短期缓存。 */
        RETRY_SOON
    }

    /**
     * 缩略图流式读取结果。
     *
     * @param descriptor 实际写出的内容描述
     * @param freshness 响应的可缓存程度
     * @param sourceFileId 封面原图文件标识，用于派生对象缺失时失效映射
     */
    public record ThumbnailStream(
            CoverStreamDescriptor descriptor,
            ThumbnailFreshness freshness,
            UUID sourceFileId
    ) {
    }

    /**
     * 校验封面缩略图可被当前用户读取并返回流式描述。
     *
     * <p>缩略图缺失时按需派生；原图不受理、派生并发达到上限或生成失败时回退原图描述，
     * 因此该入口始终能渲染出图像，只是尺寸可能未缩小。调用方须按
     * {@link ThumbnailStream#freshness()} 区分缓存策略：回退的原图既不能长期占住稳定
     * 缩略图路径，也不能按分钟反复下载。</p>
     *
     * @param ownerUserId 请求用户标识
     * @param fileId 封面原图文件标识
     * @return 缩略图或回退原图的流式读取结果
     */
    public ThumbnailStream prepareThumbnailStream(UUID ownerUserId, UUID fileId) {
        CoverStreamDescriptor source = prepareCoverStream(ownerUserId, fileId);
        // 派生键跟随封面内容所有者，共享成员不会在各自命名空间重复生成同一张缩略图。
        UUID catalogOwnerId = source.ownerUserId();
        MusicCoverThumbnailService.ThumbnailResult result = coverThumbnailService.ensureThumbnail(
                catalogOwnerId,
                fileId,
                source.sizeBytes()
        );
        UUID thumbnailFileId = result.fileId();
        if (thumbnailFileId == null) {
            return new ThumbnailStream(
                    source,
                    result.retryLater()
                            ? ThumbnailFreshness.RETRY_SOON
                            : ThumbnailFreshness.STABLE_FALLBACK,
                    fileId
            );
        }
        if (thumbnailFileId.equals(fileId)) {
            return new ThumbnailStream(source, ThumbnailFreshness.DERIVED, fileId);
        }
        // 派生缩略图与原图同 owner，免二次归属校验；仍读元数据取 MIME 与字节数。
        // 若缓存命中已失效节点，立即驱逐进程内映射并回退原图（短缓存），避免 10 分钟内持续 404。
        try {
            return new ThumbnailStream(
                    prepareDerivedDescriptor(catalogOwnerId, thumbnailFileId),
                    ThumbnailFreshness.DERIVED,
                    fileId
            );
        } catch (BusinessException ex) {
            coverThumbnailService.invalidateResolution(fileId);
            return new ThumbnailStream(source, ThumbnailFreshness.RETRY_SOON, fileId);
        }
    }

    /**
     * 读取同 owner 派生资产的流式描述，不做二次归属校验。
     */
    private CoverStreamDescriptor prepareDerivedDescriptor(UUID ownerUserId, UUID fileId) {
        FileDescriptor node = fileMetadataQueryService.findActiveById(fileId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "封面文件不存在"));
        if (!NodeType.FILE.getValue().equals(node.nodeType())
                || node.sizeBytes() > processingLimits.getMaxStreamCoverBytes()) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "封面文件不存在");
        }
        String contentType = node.mimeType();
        if (contentType == null || contentType.isBlank()) {
            contentType = "image/jpeg";
        }
        return new CoverStreamDescriptor(ownerUserId, fileId, contentType, node.sizeBytes());
    }

    /**
     * 将封面内容流式写出。流句柄由本方法持有并在写完后关闭。
     *
     * @param descriptor 权限校验后的流式描述
     * @param outputStream 响应输出流
     * @throws IOException 内容读取或写出失败
     */
    public void streamCover(CoverStreamDescriptor descriptor, OutputStream outputStream) throws IOException {
        try (FileContentStream content = fileQueryService.openReadableFileContent(
                descriptor.ownerUserId(), descriptor.fileId())) {
            content.inputStream().transferTo(outputStream);
        }
    }

    /**
     * 写出缩略图内容；派生对象读失败时失效映射并抛出，下次请求重新派生或回退原图。
     *
     * @param thumbnail 缩略图流式读取结果
     * @param outputStream 响应输出流
     * @throws IOException 内容读取或写出失败
     */
    public void streamThumbnail(ThumbnailStream thumbnail, OutputStream outputStream) throws IOException {
        try {
            streamCover(thumbnail.descriptor(), outputStream);
        } catch (IOException | RuntimeException ex) {
            if (thumbnail.freshness() == ThumbnailFreshness.DERIVED) {
                coverThumbnailService.invalidateResolution(thumbnail.sourceFileId());
            }
            throw ex;
        }
    }

    /**
     * 将用户上传的图片保存为音乐封面资产。
     *
     * @param ownerUserId 所属用户标识
     * @param file 上传文件
     * @return 封面文件标识
     */
    public MusicCoverUploadDto upload(UUID ownerUserId, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "封面文件不能为空");
        }
        if (file.getSize() > processingLimits.getMaxCoverUploadBytes()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "封面文件不能超过 8MB");
        }
        try {
            try (InputStream raw = file.getInputStream();
                 PushbackInputStream input = new PushbackInputStream(raw, 32)) {
                byte[] header = input.readNBytes(32);
                input.unread(header);
                ImageType imageType = detectImageType(header);
                UUID resourceId = UUID.randomUUID();
                UUID fileId = derivedAssetStorageService.store(
                        ownerUserId,
                        "MUSIC_COVER",
                        resourceId,
                        "COVER",
                        "cover_" + resourceId + imageType.extension(),
                        imageType.mimeType(),
                        input
                );
                log.info("音乐封面已上传: userId={}, fileId={}", ownerUserId, fileId);
                return new MusicCoverUploadDto(fileId);
            }
        } catch (IOException ex) {
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "封面文件读取失败");
        }
    }

    /**
     * 校验已落库的远程封面满足字节数上限、图片魔数与图像头尺寸约束，防止非图片或超大文件滞留派生存储。
     *
     * @param ownerUserId 归属用户标识
     * @param fileId 派生封面文件标识
     * @param maxBytes 允许的最大字节数
     * @return 合法图片返回 true，否则返回 false
     */
    public boolean validateStoredCoverAsset(UUID ownerUserId, UUID fileId, long maxBytes) {
        if (ownerUserId == null || fileId == null) {
            return false;
        }
        FileDescriptor node = fileMetadataQueryService.findActiveById(fileId).orElse(null);
        if (node == null
                || !NodeType.FILE.getValue().equals(node.nodeType())
                || node.sizeBytes() <= 0
                || node.sizeBytes() > maxBytes) {
            return false;
        }
        try (FileContentStream content = fileQueryService.openReadableFileContent(ownerUserId, fileId);
             BufferedInputStream buffered = new BufferedInputStream(content.inputStream(), 64 * 1024)) {
            buffered.mark(64);
            byte[] header = buffered.readNBytes(32);
            ImageType imageType = detectImageType(header);
            buffered.reset();
            if ("image/webp".equals(imageType.mimeType())) {
                return true;
            }
            try (ImageInputStream imageInput = ImageIO.createImageInputStream(buffered)) {
                if (imageInput == null) {
                    return false;
                }
                Iterator<ImageReader> readers = ImageIO.getImageReaders(imageInput);
                if (!readers.hasNext()) {
                    return false;
                }
                ImageReader reader = readers.next();
                try {
                    reader.setInput(imageInput, true, true);
                    int width = reader.getWidth(0);
                    int height = reader.getHeight(0);
                    return width > 0 && height > 0 && width <= 16_384 && height <= 16_384;
                } finally {
                    reader.dispose();
                }
            }
        } catch (IOException | RuntimeException ex) {
            log.warn("远程音乐封面内容校验未通过: fileId={}, errorType={}", fileId, ex.getClass().getSimpleName());
            return false;
        }
    }

    /**
     * 校验封面文件属于当前用户且为图片。
     *
     * @param ownerUserId 所属用户标识
     * @param fileId 封面文件标识
     */
    public void validateOwnedCover(UUID ownerUserId, UUID fileId) {
        if (fileId != null) {
            fileQueryService.validateOwnedImage(ownerUserId, fileId);
        }
    }

    private ImageType detectImageType(byte[] bytes) {
        if (isJpeg(bytes)) {
            return new ImageType("image/jpeg", ".jpg");
        }
        if (startsWith(bytes, new byte[]{(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A})) {
            return new ImageType("image/png", ".png");
        }
        if (startsWith(bytes, "GIF87a".getBytes(StandardCharsets.US_ASCII))
                || startsWith(bytes, "GIF89a".getBytes(StandardCharsets.US_ASCII))) {
            return new ImageType("image/gif", ".gif");
        }
        if (bytes.length >= 12
                && startsWith(bytes, "RIFF".getBytes(StandardCharsets.US_ASCII))
                && matchesAt(bytes, 8, "WEBP".getBytes(StandardCharsets.US_ASCII))) {
            return new ImageType("image/webp", ".webp");
        }
        throw new BusinessException(ErrorCode.PARAM_ERROR, "仅支持 JPEG、PNG、GIF 或 WebP 封面");
    }

    private boolean isJpeg(byte[] bytes) {
        return bytes.length >= 3
                && bytes[0] == (byte) 0xFF
                && bytes[1] == (byte) 0xD8
                && bytes[2] == (byte) 0xFF;
    }

    private boolean startsWith(byte[] bytes, byte[] prefix) {
        return matchesAt(bytes, 0, prefix);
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

    private record ImageType(String mimeType, String extension) {
    }
}
