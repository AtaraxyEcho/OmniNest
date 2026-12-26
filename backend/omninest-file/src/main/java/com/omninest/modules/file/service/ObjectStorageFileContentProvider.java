package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.InlineContentPolicy;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.dto.FileContentRange;
import com.omninest.modules.file.dto.FileContentResource;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.dto.FileProcessInput;
import com.omninest.modules.file.dto.MediaDeliveryTarget;
import com.omninest.modules.file.repository.FileObjectRepository;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/**
 * 托管对象存储文件内容提供者。
 *
 * @author OmniNest
 */
@Service
@RequiredArgsConstructor
public class ObjectStorageFileContentProvider implements FileContentProvider {
    /**
     * 封面/缩略类派生资产的预签名有效期。取 2 小时以覆盖长会话场景；
     * 前端另有失败重签闭环兜底，不依赖无限延长。
     */
    private static final Duration DOWNLOAD_URL_TTL = Duration.ofHours(2);
    private static final String PROVIDER_TYPE = "OBJECT_STORAGE";

    private final FileObjectRepository fileObjectRepository;
    private final ObjectStorageClient objectStorageClient;

    @Override
    public String providerType() {
        return PROVIDER_TYPE;
    }

    @Override
    public boolean supports(FileNode node) {
        return node.getCurrentObjectId() != null;
    }

    @Override
    public FileContentStream open(FileNode node) {
        FileObject object = requireObject(node);
        return new FileContentStream(
                objectStorageClient.getObject(new ObjectStorageKey(object.getBucketName(), object.getObjectKey())),
                node.getName(),
                object.getSizeBytes(),
                object.getMimeType()
        );
    }

    @Override
    public FileDownloadUrlDto createDownloadUrl(FileNode node) {
        FileObject object = requireObject(node);
        String url = createSafeDownloadUrl(node.getName(), object).toString();
        return new FileDownloadUrlDto(node.getId(), node.getName(), url, Instant.now().plus(DOWNLOAD_URL_TTL));
    }

    @Override
    public FileDownloadUrlDto createDownloadUrl(FileNode node, FileObject object) {
        String url = createSafeDownloadUrl(node.getName(), object).toString();
        return new FileDownloadUrlDto(node.getId(), node.getName(), url, Instant.now().plus(DOWNLOAD_URL_TTL));
    }

    /**
     * 危险类型强制附件下载；普通类型维持内联语义以保留在线预览能力。
     */
    private URI createSafeDownloadUrl(String fileName, FileObject object) {
        ObjectStorageKey key = new ObjectStorageKey(object.getBucketName(), object.getObjectKey());
        if (!InlineContentPolicy.isExecutable(object.getMimeType())) {
            return objectStorageClient.createDownloadUrl(key, DOWNLOAD_URL_TTL);
        }
        String encodedName = URLEncoder.encode(fileName, StandardCharsets.UTF_8).replace("+", "%20");
        return objectStorageClient.createDownloadUrl(
                key,
                DOWNLOAD_URL_TTL,
                InlineContentPolicy.FALLBACK_MIME_TYPE,
                "attachment; filename*=UTF-8''" + encodedName
        );
    }

    @Override
    public FileProcessInput createProcessInput(FileNode node) {
        return new FileProcessInput(node.getId(), PROVIDER_TYPE, createDownloadUrl(node).downloadUrl());
    }

    @Override
    public FileProcessInput createContainerProcessInput(FileNode node) {
        FileObject object = requireObject(node);
        URI url = objectStorageClient.createContainerDownloadUrl(
                new ObjectStorageKey(object.getBucketName(), object.getObjectKey()),
                DOWNLOAD_URL_TTL
        );
        return new FileProcessInput(node.getId(), PROVIDER_TYPE, url.toString());
    }

    @Override
    public Optional<FileContentResource> findRangeResource(FileNode node) {
        return Optional.empty();
    }

    @Override
    public Optional<FileContentRange> openRange(FileNode node, long offset, long length) {
        FileObject object = requireObject(node);
        ObjectStorageKey key = new ObjectStorageKey(object.getBucketName(), object.getObjectKey());
        return Optional.of(new FileContentRange(
                objectStorageClient.getObject(key, offset, length),
                object.getSizeBytes()));
    }

    @Override
    public MediaDeliveryTarget resolvePlaybackDelivery(
            FileNode node,
            MediaDeliveryTarget.DeliveryContext context
    ) {
        FileObject object = requireObject(node);
        boolean forceAttachment = context != null && context.attachmentDownload();
        URI uri = forceAttachment
                ? createAttachmentDownloadUrl(node.getName(), object)
                : createSafeDownloadUrl(node.getName(), object);
        boolean mixedContent = context != null
                && context.httpsRequest()
                && "http".equalsIgnoreCase(uri.getScheme());
        if (!mixedContent) {
            return new MediaDeliveryTarget.RedirectUrl(
                    uri,
                    Instant.now().plus(DOWNLOAD_URL_TTL),
                    node.getName(),
                    object.getMimeType(),
                    object.getSizeBytes()
            );
        }
        ObjectStorageKey key = new ObjectStorageKey(object.getBucketName(), object.getObjectKey());
        return new MediaDeliveryTarget.StreamRange(
                (offset, length) -> Optional.of(new FileContentRange(
                        length > 0L
                                ? objectStorageClient.getObject(key, offset, length)
                                : objectStorageClient.getObject(key),
                        object.getSizeBytes())),
                node.getName(),
                object.getSizeBytes(),
                object.getMimeType(),
                null
        );
    }

    private URI createAttachmentDownloadUrl(String fileName, FileObject object) {
        ObjectStorageKey key = new ObjectStorageKey(object.getBucketName(), object.getObjectKey());
        String encodedName = URLEncoder.encode(fileName, StandardCharsets.UTF_8).replace("+", "%20");
        String contentType = InlineContentPolicy.isExecutable(object.getMimeType())
                ? InlineContentPolicy.FALLBACK_MIME_TYPE
                : object.getMimeType();
        return objectStorageClient.createDownloadUrl(
                key,
                DOWNLOAD_URL_TTL,
                contentType,
                "attachment; filename*=UTF-8''" + encodedName
        );
    }

    private FileObject requireObject(FileNode node) {
        if (node.getCurrentObjectId() == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件对象不存在");
        }
        return fileObjectRepository.findById(node.getCurrentObjectId())
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件对象不存在"));
    }
}
