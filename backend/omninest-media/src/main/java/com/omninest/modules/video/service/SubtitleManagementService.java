package com.omninest.modules.video.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.media.config.MediaProcessingLimitsProperties;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.video.domain.MediaSubtitleTrack;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.dto.MovieDtos.SubtitleTrackDto;
import com.omninest.modules.video.dto.MovieDtos.SubtitleUpdateRequest;
import com.omninest.modules.video.dto.MovieDtos.SubtitleUploadRequest;
import com.omninest.modules.video.repository.MediaSubtitleTrackRepository;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import java.io.IOException;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Supplier;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

@Slf4j
@Service
public class SubtitleManagementService {

    private static final Set<String> SUBTITLE_EXTENSIONS = Set.of(
            "srt", "vtt", "ass", "ssa", "sub", "ttml"
    );

    private final MediaProcessingLimitsProperties processingLimits;
    private final MediaSubtitleTrackRepository subtitleTrackRepository;
    private final MediaVideoItemRepository videoItemRepository;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final FileQueryService fileQueryService;
    private final MediaContentAccessService mediaContentAccessService;
    private final MediaLibraryAccessService mediaLibraryAccessService;
    private final MediaPlaybackTokenService mediaPlaybackTokenService;
    private final MediaSyncEventService syncEventService;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final PlatformTransactionManager transactionManager;

    SubtitleManagementService(
            MediaProcessingLimitsProperties processingLimits,
            MediaSubtitleTrackRepository subtitleTrackRepository,
            MediaVideoItemRepository videoItemRepository,
            FileLifecycleGuard fileLifecycleGuard,
            FileQueryService fileQueryService,
            MediaContentAccessService mediaContentAccessService,
            MediaLibraryAccessService mediaLibraryAccessService,
            MediaPlaybackTokenService mediaPlaybackTokenService,
            MediaSyncEventService syncEventService,
            DerivedAssetStorageService derivedAssetStorageService
    ) {
        this(processingLimits, subtitleTrackRepository, videoItemRepository, fileLifecycleGuard,
                fileQueryService, mediaContentAccessService, mediaLibraryAccessService,
                mediaPlaybackTokenService, syncEventService, derivedAssetStorageService, null);
    }

    @Autowired
    public SubtitleManagementService(
            MediaProcessingLimitsProperties processingLimits,
            MediaSubtitleTrackRepository subtitleTrackRepository,
            MediaVideoItemRepository videoItemRepository,
            FileLifecycleGuard fileLifecycleGuard,
            FileQueryService fileQueryService,
            MediaContentAccessService mediaContentAccessService,
            MediaLibraryAccessService mediaLibraryAccessService,
            MediaPlaybackTokenService mediaPlaybackTokenService,
            MediaSyncEventService syncEventService,
            DerivedAssetStorageService derivedAssetStorageService,
            PlatformTransactionManager transactionManager
    ) {
        this.processingLimits = processingLimits;
        this.subtitleTrackRepository = subtitleTrackRepository;
        this.videoItemRepository = videoItemRepository;
        this.fileLifecycleGuard = fileLifecycleGuard;
        this.fileQueryService = fileQueryService;
        this.mediaContentAccessService = mediaContentAccessService;
        this.mediaLibraryAccessService = mediaLibraryAccessService;
        this.mediaPlaybackTokenService = mediaPlaybackTokenService;
        this.syncEventService = syncEventService;
        this.derivedAssetStorageService = derivedAssetStorageService;
        this.transactionManager = transactionManager;
    }

    @Transactional(readOnly = true)
    public List<SubtitleTrackDto> list(UUID ownerUserId, UUID videoItemId) {
        MediaVideoItem item = mediaContentAccessService.requireReadableVideo(ownerUserId, videoItemId);
        // 字幕列表仅需浏览权，只能签发专用 SUBTITLE 令牌，防止浏览成员拿去访问 /stream 原片流。
        MediaPlaybackTokenService.IssuedMediaToken token =
                mediaPlaybackTokenService.issueSubtitle(ownerUserId, videoItemId);
        return subtitleTrackRepository
                .findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(item.getOwnerUserId(), videoItemId)
                .stream()
                .map(track -> toReadDto(videoItemId, token.token(), track))
                .toList();
    }

    public SubtitleTrackDto upload(UUID operatorUserId, UUID videoItemId, SubtitleUploadRequest request) {
        MediaVideoItem item = findWritableVideoItem(operatorUserId, videoItemId);
        UUID catalogOwnerId = item.getOwnerUserId();
        FileDescriptor sourceFile = validateSubtitleFile(operatorUserId, request.fileNodeId());
        UUID effectiveFileNodeId = request.fileNodeId();
        UUID stagedDerivedId = null;
        if (!operatorUserId.equals(catalogOwnerId)) {
            // 共享库管理员从个人网盘上传字幕时，先在事务外拷贝为目录所有者名下的 DERIVED 字幕，
            // 否则播放端按 catalogOwnerId 查文件会 404。
            stagedDerivedId = materializeDerivedSubtitle(
                    catalogOwnerId, operatorUserId, videoItemId, request.fileNodeId(), sourceFile);
            effectiveFileNodeId = stagedDerivedId;
        }
        final UUID boundFileNodeId = effectiveFileNodeId;
        try {
            return executeInTransaction(() -> {
                List<MediaSubtitleTrack> existing = subtitleTrackRepository
                        .findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(catalogOwnerId, videoItemId);
                int maxOrder = existing.stream()
                        .mapToInt(MediaSubtitleTrack::getSortOrder)
                        .max()
                        .orElse(0);

                MediaSubtitleTrack track = new MediaSubtitleTrack();
                track.setId(UUID.randomUUID());
                track.setOwnerUserId(catalogOwnerId);
                track.setVideoItemId(videoItemId);
                track.setFileNodeId(boundFileNodeId);
                track.setLanguage(request.language() != null ? request.language() : "und");
                track.setLabel(request.label() != null ? request.label() : "字幕");
                track.setTrackKind(request.kind() != null ? request.kind() : "SUBTITLE");
                track.setSortOrder(maxOrder + 1);
                subtitleTrackRepository.save(track);
                recordSubtitleEvent(catalogOwnerId, videoItemId);
                return toDto(catalogOwnerId, operatorUserId, track);
            });
        } catch (RuntimeException exception) {
            if (stagedDerivedId != null) {
                removeDerivedSubtitle(catalogOwnerId, stagedDerivedId);
            }
            throw exception;
        }
    }

    private UUID materializeDerivedSubtitle(
            UUID catalogOwnerId,
            UUID operatorUserId,
            UUID videoItemId,
            UUID sourceFileNodeId,
            FileDescriptor sourceFile
    ) {
        try (FileContentStream stream = fileQueryService.openOwnedFileContent(operatorUserId, sourceFileNodeId)) {
            String rawName = stream.fileName() != null && !stream.fileName().isBlank()
                    ? stream.fileName()
                    : (sourceFile.name() != null && !sourceFile.name().isBlank() ? sourceFile.name() : "subtitle.srt");
            String derivedName = UUID.randomUUID().toString().substring(0, 8) + "_" + rawName;
            String mimeType = stream.mimeType() != null && !stream.mimeType().isBlank()
                    ? stream.mimeType()
                    : "text/plain";
            return derivedAssetStorageService.store(
                    catalogOwnerId,
                    "VIDEO_ITEM",
                    videoItemId,
                    "SUBTITLE",
                    derivedName,
                    mimeType,
                    stream.inputStream(),
                    SpaceType.PERSONAL
            );
        } catch (IOException exception) {
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "读取字幕文件失败");
        }
    }

    private <T> T executeInTransaction(Supplier<T> action) {
        if (transactionManager == null) {
            return action.get();
        }
        return new TransactionTemplate(transactionManager).execute(status -> action.get());
    }

    @Transactional(rollbackFor = Exception.class)
    public SubtitleTrackDto update(UUID operatorUserId, UUID subtitleId, SubtitleUpdateRequest request) {
        MediaSubtitleTrack track = findWritableTrack(operatorUserId, subtitleId);
        if (request.language() != null) {
            track.setLanguage(request.language());
        }
        if (request.label() != null) {
            track.setLabel(request.label());
        }
        if (request.kind() != null) {
            track.setTrackKind(request.kind());
        }
        subtitleTrackRepository.save(track);
        recordSubtitleEvent(track.getOwnerUserId(), track.getVideoItemId());
        return toDto(track.getOwnerUserId(), operatorUserId, track);
    }

    @Transactional(rollbackFor = Exception.class)
    public void delete(UUID operatorUserId, UUID subtitleId) {
        MediaSubtitleTrack track = findWritableTrack(operatorUserId, subtitleId);
        // 无论内嵌提取还是共享库管理员派生上传的字幕，统一调度派生清理；
        // derivedAssetStorageService.deleteOwned 仅删除 sourceType=DERIVED 节点，对用户网盘原文件为安全空操作。
        UUID derivedCandidateFileId = track.getFileNodeId();
        UUID catalogOwnerId = track.getOwnerUserId();
        subtitleTrackRepository.delete(track);
        recordSubtitleEvent(catalogOwnerId, track.getVideoItemId());
        if (derivedCandidateFileId != null) {
            scheduleDerivedSubtitleCleanup(catalogOwnerId, derivedCandidateFileId);
        }
    }

    // 轨道行提交后再删派生文件：事务回滚时轨道仍指向它，提前删除会留下空字幕。
    private void scheduleDerivedSubtitleCleanup(UUID ownerUserId, UUID fileNodeId) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    removeDerivedSubtitle(ownerUserId, fileNodeId);
                }
            });
            return;
        }
        removeDerivedSubtitle(ownerUserId, fileNodeId);
    }

    private void removeDerivedSubtitle(UUID ownerUserId, UUID fileNodeId) {
        try {
            // deleteOwned 只接受 sourceType=DERIVED 的节点，同名用户文件不会被误删。
            derivedAssetStorageService.deleteOwned(ownerUserId, fileNodeId);
        } catch (RuntimeException exception) {
            log.warn("删除提取字幕的派生文件失败: fileNodeId={}, errorType={}",
                    fileNodeId, exception.getClass().getSimpleName());
        }
    }

    /** 字幕轨道增删改后按所属影片发出 VIDEO 作用域失效事件，resourceId 固定为影片 ID。 */
    private void recordSubtitleEvent(UUID ownerUserId, UUID videoItemId) {
        syncEventService.record(
                ownerUserId,
                SyncScope.VIDEO,
                "VIDEO_ITEM",
                videoItemId == null ? null : videoItemId.toString(),
                SyncAction.UPDATED,
                null,
                Map.of()
        );
    }

    private MediaSubtitleTrack findWritableTrack(UUID operatorUserId, UUID subtitleId) {
        MediaSubtitleTrack track = subtitleTrackRepository.findById(subtitleId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "字幕轨道不存在"));
        if (track.getOwnerUserId().equals(operatorUserId)) {
            return track;
        }
        // 非轨道所有者仅当具备所属视频（共享库管理员）写权限时允许修改/删除；无读权限时仍按 404 处理。
        try {
            findWritableVideoItem(operatorUserId, track.getVideoItemId());
            return track;
        } catch (BusinessException exception) {
            if (exception.errorCode() == ErrorCode.FORBIDDEN) {
                throw exception;
            }
            throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "字幕轨道不存在");
        }
    }

    private MediaVideoItem findWritableVideoItem(UUID operatorUserId, UUID videoItemId) {
        MediaVideoItem item = videoItemRepository.findById(videoItemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "媒体资源不存在"));
        if (item.getOwnerUserId().equals(operatorUserId)) {
            return item;
        }
        if (mediaContentAccessService.findReadableVideo(operatorUserId, videoItemId).isEmpty()) {
            throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "媒体资源不存在");
        }
        if (item.getLibrarySourceId() != null) {
            try {
                mediaLibraryAccessService.requireManage(operatorUserId, item.getLibrarySourceId());
                return item;
            } catch (BusinessException exception) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "无权管理该媒体资源的字幕");
            }
        }
        throw new BusinessException(ErrorCode.FORBIDDEN, "无权管理该媒体资源的字幕");
    }

    private FileDescriptor validateSubtitleFile(UUID ownerUserId, UUID fileNodeId) {
        FileDescriptor file = fileLifecycleGuard.requireOwnedWritable(ownerUserId, fileNodeId);
        if (!"FILE".equals(file.nodeType())) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "字幕来源必须是文件");
        }
        if (file.sizeBytes() <= 0 || file.sizeBytes() > processingLimits.getMaxSubtitleBytes()) {
            throw new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "字幕文件大小不能超过 10MB");
        }
        String fileName = file.name() == null ? "" : file.name();
        int extensionIndex = fileName.lastIndexOf('.');
        String extension = extensionIndex < 0
                ? ""
                : fileName.substring(extensionIndex + 1).toLowerCase(Locale.ROOT);
        if (!SUBTITLE_EXTENSIONS.contains(extension)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "字幕文件格式不受支持");
        }
        String mimeType = file.mimeType() == null ? "" : file.mimeType().toLowerCase(Locale.ROOT);
        if (!mimeType.isBlank()
                && !mimeType.startsWith("text/")
                && !"application/octet-stream".equals(mimeType)
                && !"application/x-subrip".equals(mimeType)
                && !"application/ttml+xml".equals(mimeType)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "字幕文件内容类型不受支持");
        }
        return file;
    }

    private SubtitleTrackDto toDto(UUID ownerUserId, MediaSubtitleTrack track) {
        return toDto(ownerUserId, ownerUserId, track);
    }

    private SubtitleTrackDto toDto(UUID primaryUserId, UUID fallbackUserId, MediaSubtitleTrack track) {
        String url = null;
        if (track.getFileNodeId() != null) {
            try {
                url = fileQueryService.createDownloadUrlAs(primaryUserId, track.getFileNodeId()).downloadUrl();
            } catch (RuntimeException exception) {
                if (fallbackUserId != null && !fallbackUserId.equals(primaryUserId)) {
                    url = fileQueryService.createDownloadUrlAs(fallbackUserId, track.getFileNodeId()).downloadUrl();
                } else {
                    throw exception;
                }
            }
        }
        boolean embedded = track.getFileNodeId() == null;
        return new SubtitleTrackDto(
                track.getId(),
                track.getLanguage(),
                track.getLabel(),
                track.getTrackKind(),
                url,
                embedded,
                track.getStreamIndex(),
                track.getCreatedAt()
        );
    }

    private SubtitleTrackDto toReadDto(UUID videoItemId, String token, MediaSubtitleTrack track) {
        boolean embedded = track.getFileNodeId() == null;
        String url = "/api/v1/public/video/items/" + videoItemId
                + "/subtitles/" + track.getId() + "?token=" + token;
        return new SubtitleTrackDto(
                track.getId(),
                track.getLanguage(),
                track.getLabel(),
                track.getTrackKind(),
                url,
                embedded,
                track.getStreamIndex(),
                track.getCreatedAt()
        );
    }
}
