package com.omninest.modules.video.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.dto.MovieDtos.MovieVideoFileDto;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** 媒体授权边界内的视频源文件清单与默认版本切换（兼容托管、本机挂载与外部云端引用文件）。 */
@Service
@RequiredArgsConstructor
public class MovieVideoFileService {
    private final MediaVideoItemRepository videoItemRepository;
    private final MediaContentAccessService mediaContentAccessService;
    private final MediaLibraryAccessService mediaLibraryAccessService;
    private final FileMetadataQueryService fileMetadataQueryService;

    @Transactional(readOnly = true)
    public List<MovieVideoFileDto> files(UUID requesterUserId, UUID videoItemId) {
        MediaVideoItem requested = mediaContentAccessService.requireReadableVideo(requesterUserId, videoItemId);
        MediaVideoItem source = requested.getSourceVideoItemId() == null
                ? requested
                : videoItemRepository.findById(requested.getSourceVideoItemId()).orElse(requested);
        List<MediaVideoItem> originals = resolveOriginalSiblings(source);
        originals = originals.stream()
                .filter(item -> mediaContentAccessService
                        .findReadableVideo(requesterUserId, item.getId()).isPresent())
                .toList();
        if (originals.isEmpty()) {
            originals = List.of(requested);
        }
        List<UUID> sourceIds = originals.stream().map(MediaVideoItem::getId).toList();
        List<MediaVideoItem> files = new ArrayList<>(originals);
        files.addAll(videoItemRepository.findReadableDerivedVersionsBySources(source.getOwnerUserId(), sourceIds));
        files.sort(Comparator.comparing(MediaVideoItem::isDefaultVersion).reversed());
        List<UUID> fileNodeIds = files.stream().map(MediaVideoItem::getFileNodeId).distinct().toList();
        Map<UUID, FileDescriptor> metadataById = fileMetadataQueryService.findByIdIn(fileNodeIds);
        return files.stream().map(item -> {
            FileDescriptor node = metadataById.get(item.getFileNodeId());
            if (node == null || node.deleted()) {
                throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在");
            }
            return new MovieVideoFileDto(
                    item.getId(),
                    item.getFileNodeId(),
                    node.name(),
                    node.sizeBytes(),
                    node.mimeType(),
                    item.getVersionLabel(),
                    item.isDefaultVersion(),
                    item.getVideoCodec(),
                    item.getAudioCodec(),
                    item.getContainerFormat(),
                    item.getResolutionWidth(),
                    item.getResolutionHeight()
            );
        }).toList();
    }

    /**
     * 将指定的原始视频版本持久化设为该影片/单集的默认播放版本，同时清除同作品其余版本的默认标记。
     */
    @Transactional(rollbackFor = Exception.class)
    public List<MovieVideoFileDto> setDefaultVersion(UUID requesterUserId, UUID videoItemId) {
        MediaVideoItem target = mediaContentAccessService.requireReadableVideo(requesterUserId, videoItemId);
        boolean writable = target.getOwnerUserId().equals(requesterUserId)
                || (target.getLibrarySourceId() != null
                && mediaLibraryAccessService.canManageLibraries(requesterUserId));
        if (!writable) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "无权修改该视频的默认版本");
        }
        if (target.getSourceVideoItemId() != null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "派生转码副本不能设为默认播放版本");
        }
        List<MediaVideoItem> siblings = resolveOriginalSiblings(target);
        List<MediaVideoItem> changed = new ArrayList<>();
        for (MediaVideoItem candidate : siblings) {
            boolean shouldBeDefault = candidate.getId().equals(target.getId());
            if (candidate.isDefaultVersion() != shouldBeDefault) {
                candidate.setDefaultVersion(shouldBeDefault);
                changed.add(candidate);
            }
        }
        if (!changed.isEmpty()) {
            videoItemRepository.saveAll(changed);
        }
        return files(requesterUserId, videoItemId);
    }

    private List<MediaVideoItem> resolveOriginalSiblings(MediaVideoItem source) {
        if (source.getMovieId() != null) {
            List<MediaVideoItem> byMovie = videoItemRepository.findOriginalsByOwnerUserIdAndMovieId(
                    source.getOwnerUserId(), source.getMovieId());
            return byMovie.isEmpty() ? List.of(source) : byMovie;
        }
        if (source.getEpisodeId() != null) {
            List<MediaVideoItem> byEpisode = videoItemRepository.findOriginalsByOwnerUserIdAndEpisodeId(
                    source.getOwnerUserId(), source.getEpisodeId());
            return byEpisode.isEmpty() ? List.of(source) : byEpisode;
        }
        return List.of(source);
    }
}
