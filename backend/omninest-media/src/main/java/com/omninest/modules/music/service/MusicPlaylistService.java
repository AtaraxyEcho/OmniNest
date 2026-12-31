package com.omninest.modules.music.service;

import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.common.api.PageClamps;
import com.omninest.common.enums.ErrorCode;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.music.domain.PlaylistType;
import com.omninest.common.error.BusinessException;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.music.domain.MusicPlaylist;
import com.omninest.modules.music.domain.MusicPlaylistItem;
import com.omninest.modules.music.domain.MusicTrack;
import com.omninest.modules.music.dto.MusicDtos.CreatePlaylistRequest;
import com.omninest.modules.music.dto.MusicDtos.MusicPlaylistDto;
import com.omninest.modules.music.dto.MusicDtos.MusicTrackDto;
import com.omninest.modules.music.dto.MusicDtos.PlaylistItemsRequest;
import com.omninest.modules.music.dto.MusicDtos.UpdatePlaylistRequest;
import com.omninest.modules.music.repository.MusicPlaylistItemRepository;
import com.omninest.modules.music.repository.MusicPlaylistRepository;
import com.omninest.modules.music.repository.MusicTrackRepository;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 音乐播放列表维护服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class MusicPlaylistService {
    private static final int LEGACY_LIST_LIMIT = 2000;
    private static final int IN_BATCH_SIZE = 500;

    private final MusicPlaylistRepository playlistRepository;
    private final MusicPlaylistItemRepository playlistItemRepository;
    private final MusicTrackRepository trackRepository;
    private final MusicLibraryService musicLibraryService;
    private final MusicCoverService musicCoverService;
    private final MusicCoverRetentionService coverRetentionService;
    private final MediaSyncEventService syncEventService;
    private final SharedSpaceAccessQuery sharedSpaceAccessQuery;

    @Transactional(readOnly = true)
    public List<MusicPlaylistDto> playlists(UUID ownerUserId) {
        List<MusicPlaylist> rawPlaylists = playlistRepository.findByOwnerUserIdOrderByUpdatedAtDesc(ownerUserId);
        if (rawPlaylists.isEmpty()) {
            return List.of();
        }
        List<MusicPlaylist> playlists = limitList(rawPlaylists, LEGACY_LIST_LIMIT, "playlists");
        List<UUID> playlistIds = playlists.stream().map(MusicPlaylist::getId).toList();
        Map<UUID, Long> countMap = countItemsByPlaylistIdsInBatches(ownerUserId, playlistIds);
        Map<UUID, String> coverMap = firstTrackCovers(ownerUserId, playlists);
        return playlists.stream()
                .map(playlist -> toDto(
                        playlist,
                        countMap.getOrDefault(playlist.getId(), 0L),
                        coverMap.get(playlist.getId())
                ))
                .toList();
    }

    @Transactional(rollbackFor = Exception.class)
    public MusicPlaylistDto create(UUID ownerUserId, CreatePlaylistRequest request) {
        log.info("创建播放列表: name={}, userId={}", request.name(), ownerUserId);
        MusicPlaylist playlist = new MusicPlaylist();
        playlist.setOwnerUserId(ownerUserId);
        playlist.setName(request.name().trim());
        playlist.setDescription(request.description());
        musicCoverService.validateOwnedCover(ownerUserId, request.coverFileId());
        playlist.setCoverFileId(request.coverFileId());
        MusicPlaylist saved = playlistRepository.save(playlist);
        recordPlaylistEvent(ownerUserId, saved, SyncAction.CREATED);
        return toDto(saved, 0, null);
    }

    @Transactional(rollbackFor = Exception.class)
    public MusicPlaylistDto update(UUID ownerUserId, UUID playlistId, UpdatePlaylistRequest request) {
        MusicPlaylist playlist = requireCustomPlaylist(ownerUserId, playlistId);
        playlist.setName(request.name().trim());
        playlist.setDescription(request.description());
        UUID previousCoverFileId = playlist.getCoverFileId();
        if (Boolean.TRUE.equals(request.clearCover())) {
            playlist.setCoverFileId(null);
        } else if (request.coverFileId() != null) {
            musicCoverService.validateOwnedCover(ownerUserId, request.coverFileId());
            playlist.setCoverFileId(request.coverFileId());
        }
        MusicPlaylist saved = playlistRepository.save(playlist);
        // 封面未变时仍被自身引用，回收服务会跳过；显式判断保持与曲目一致。
        if (previousCoverFileId != null && !previousCoverFileId.equals(saved.getCoverFileId())) {
            coverRetentionService.releaseUnreferenced(ownerUserId, previousCoverFileId);
        }
        recordPlaylistEvent(ownerUserId, saved, SyncAction.UPDATED);
        return toDto(
                saved,
                playlistItemRepository.countByOwnerUserIdAndPlaylistId(ownerUserId, playlistId),
                firstTrackCover(ownerUserId, playlistId)
        );
    }

    @Transactional(rollbackFor = Exception.class)
    public void delete(UUID ownerUserId, UUID playlistId) {
        log.info("删除播放列表: playlistId={}, userId={}", playlistId, ownerUserId);
        MusicPlaylist playlist = requireCustomPlaylist(ownerUserId, playlistId);
        UUID coverFileId = playlist.getCoverFileId();
        playlistItemRepository.deleteByOwnerUserIdAndPlaylistId(ownerUserId, playlistId);
        playlistRepository.delete(playlist);
        coverRetentionService.releaseUnreferenced(ownerUserId, coverFileId);
        recordPlaylistEvent(ownerUserId, playlist, SyncAction.DELETED);
    }

    @Transactional(readOnly = true)
    public Page<MusicTrackDto> playlistTracksPage(UUID ownerUserId, UUID playlistId, int page, int size) {
        int safePage = PageClamps.safePage(page);
        int safeSize = PageClamps.safeSize(size);
        Pageable pageable = PageRequest.of(safePage, safeSize);
        requirePlaylist(ownerUserId, playlistId);
        Page<MusicPlaylistItem> itemPage = playlistItemRepository
                .findByOwnerUserIdAndPlaylistIdOrderBySortOrderAscCreatedAtAsc(
                        ownerUserId, playlistId, pageable);
        List<UUID> trackIds = itemPage.getContent().stream()
                .map(MusicPlaylistItem::getTrackId)
                .toList();
        if (trackIds.isEmpty()) {
            return new PageImpl<>(List.of(), pageable, itemPage.getTotalElements());
        }
        Map<UUID, MusicTrack> tracksById =
                trackRepository.findTracksVisibleToUserByIds(
                        ownerUserId, sharedVisibility(ownerUserId), trackIds).stream()
                        .collect(Collectors.toMap(
                                MusicTrack::getId,
                                Function.identity()
                        ));
        List<MusicTrack> orderedTracks = trackIds.stream()
                .map(tracksById::get)
                .filter(Objects::nonNull)
                .toList();
        List<MusicTrackDto> content =
                musicLibraryService.toTrackSummaryDtos(ownerUserId, orderedTracks);
        return new PageImpl<>(content, pageable, itemPage.getTotalElements());
    }

    @Transactional(readOnly = true)
    public List<MusicTrackDto> playlistTracks(UUID ownerUserId, UUID playlistId) {
        requirePlaylist(ownerUserId, playlistId);
        List<UUID> trackIds = limitList(
                playlistItemRepository
                        .findByOwnerUserIdAndPlaylistIdOrderBySortOrderAscCreatedAtAsc(ownerUserId, playlistId)
                        .stream()
                        .map(MusicPlaylistItem::getTrackId)
                        .toList(),
                LEGACY_LIST_LIMIT,
                "playlistTracks");
        if (trackIds.isEmpty()) {
            return List.of();
        }
        Map<UUID, MusicTrack> tracksById =
                findVisibleTracksByIdsInBatches(ownerUserId, sharedVisibility(ownerUserId), trackIds).stream()
                        .collect(Collectors.toMap(
                                MusicTrack::getId,
                                Function.identity(),
                                (first, second) -> first
                        ));
        List<MusicTrack> orderedTracks = trackIds.stream()
                .map(tracksById::get)
                .filter(Objects::nonNull)
                .toList();
        // 收藏标记必须按当前用户回查：写死 false 会让歌单里每首红心都显示未收藏，
        // 用户点一次反而把已收藏的曲目取消掉。
        return musicLibraryService.toTrackSummaryDtos(ownerUserId, orderedTracks);
    }

    @Transactional(rollbackFor = Exception.class)
    public MusicPlaylistDto addItems(UUID ownerUserId, UUID playlistId, PlaylistItemsRequest request) {
        log.info("添加曲目到播放列表: playlistId={}, count={}", playlistId, request.trackIds().size());
        MusicPlaylist playlist = requireCustomPlaylist(ownerUserId, playlistId);
        List<UUID> dedupedTrackIds = new ArrayList<>(new LinkedHashSet<>(request.trackIds()));
        Set<UUID> existingTrackIds = trackRepository.findTracksVisibleToUserByIds(
                        ownerUserId, sharedVisibility(ownerUserId), dedupedTrackIds)
                .stream()
                .map(MusicTrack::getId)
                .collect(Collectors.toSet());
        List<UUID> missing = dedupedTrackIds.stream().filter(id -> !existingTrackIds.contains(id)).toList();
        if (!missing.isEmpty()) {
            throw new BusinessException(
                    ErrorCode.MEDIA_NOT_FOUND,
                    "曲目不存在: " + missing.get(0)
            );
        }
        List<UUID> alreadyInPlaylistList = playlistItemRepository.findExistingTrackIdsInPlaylist(
                ownerUserId, playlistId, dedupedTrackIds);
        Set<UUID> alreadyInPlaylist = alreadyInPlaylistList == null
                ? Set.of()
                : new HashSet<>(alreadyInPlaylistList);
        List<UUID> toInsert = dedupedTrackIds.stream()
                .filter(id -> !alreadyInPlaylist.contains(id))
                .toList();
        if (!toInsert.isEmpty()) {
            int maxOrder = playlistItemRepository.findMaxSortOrderByOwnerUserIdAndPlaylistId(
                    ownerUserId, playlistId);
            int startOrder = maxOrder >= 0
                    ? maxOrder + 1
                    : (int) playlistItemRepository.countByOwnerUserIdAndPlaylistId(ownerUserId, playlistId);
            List<MusicPlaylistItem> items = new ArrayList<>(toInsert.size());
            int offset = 0;
            for (UUID trackId : toInsert) {
                MusicPlaylistItem item = new MusicPlaylistItem();
                item.setOwnerUserId(ownerUserId);
                item.setPlaylistId(playlistId);
                item.setTrackId(trackId);
                item.setSortOrder(startOrder + offset++);
                items.add(item);
            }
            playlistItemRepository.saveAll(items);
            playlist.setUpdatedAt(Instant.now());
            playlist = playlistRepository.save(playlist);
        }
        recordPlaylistEvent(ownerUserId, playlist, SyncAction.UPDATED);
        return toDto(
                playlist,
                playlistItemRepository.countByOwnerUserIdAndPlaylistId(ownerUserId, playlistId),
                firstTrackCover(ownerUserId, playlistId)
        );
    }

    @Transactional(rollbackFor = Exception.class)
    public MusicPlaylistDto removeItems(UUID ownerUserId, UUID playlistId, PlaylistItemsRequest request) {
        log.info("移除播放列表曲目: playlistId={}, count={}", playlistId, request.trackIds().size());
        MusicPlaylist playlist = requireCustomPlaylist(ownerUserId, playlistId);
        playlistItemRepository.deleteByOwnerUserIdAndPlaylistIdAndTrackIdIn(
                ownerUserId,
                playlistId,
                request.trackIds()
        );
        playlistItemRepository.flush();
        recordPlaylistEvent(ownerUserId, playlist, SyncAction.UPDATED);
        return toDto(
                playlist,
                playlistItemRepository.countByOwnerUserIdAndPlaylistId(ownerUserId, playlistId),
                firstTrackCover(ownerUserId, playlistId)
        );
    }

    /**
     * 按请求顺序重排用户自建歌单内的曲目顺序。
     *
     * <p>若请求只包含部分曲目（如分页加载场景或并发新增），未列出的既有条目将按原相对顺序追加在末尾，
     * 避免截断或丢失曲目。</p>
     *
     * @param ownerUserId 当前用户 ID
     * @param playlistId 歌单 ID
     * @param request 目标曲目顺序
     * @return 更新后的歌单摘要
     */
    @Transactional(rollbackFor = Exception.class)
    public MusicPlaylistDto reorderItems(UUID ownerUserId, UUID playlistId, PlaylistItemsRequest request) {
        log.info("调整播放列表曲目顺序: playlistId={}, count={}", playlistId, request.trackIds().size());
        MusicPlaylist playlist = requireCustomPlaylist(ownerUserId, playlistId);
        List<MusicPlaylistItem> existing = playlistItemRepository
                .findByOwnerUserIdAndPlaylistIdOrderBySortOrderAscCreatedAtAsc(ownerUserId, playlistId);
        if (existing.isEmpty()) {
            return toDto(playlist, 0L, null);
        }
        Map<UUID, Deque<MusicPlaylistItem>> buckets = new LinkedHashMap<>();
        for (MusicPlaylistItem item : existing) {
            buckets.computeIfAbsent(item.getTrackId(), ignored -> new ArrayDeque<>()).addLast(item);
        }
        List<MusicPlaylistItem> reordered = new ArrayList<>(existing.size());
        for (UUID trackId : request.trackIds()) {
            Deque<MusicPlaylistItem> queue = buckets.get(trackId);
            if (queue != null && !queue.isEmpty()) {
                reordered.add(queue.removeFirst());
            }
        }
        for (Deque<MusicPlaylistItem> remaining : buckets.values()) {
            while (!remaining.isEmpty()) {
                reordered.add(remaining.removeFirst());
            }
        }
        for (int i = 0; i < reordered.size(); i++) {
            reordered.get(i).setSortOrder(i);
        }
        playlistItemRepository.saveAll(reordered);
        recordPlaylistEvent(ownerUserId, playlist, SyncAction.UPDATED);
        return toDto(
                playlist,
                existing.size(),
                firstTrackCover(ownerUserId, playlistId)
        );
    }

    private MusicPlaylist requirePlaylist(UUID ownerUserId, UUID playlistId) {
        return playlistRepository.findByIdAndOwnerUserId(playlistId, ownerUserId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "播放列表不存在"));
    }

    private MusicPlaylist requireCustomPlaylist(UUID ownerUserId, UUID playlistId) {
        MusicPlaylist playlist = requirePlaylist(ownerUserId, playlistId);
        if (!PlaylistType.CUSTOM.getValue().equals(playlist.getPlaylistType())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "仅支持修改用户自建歌单");
        }
        return playlist;
    }

    private Map<UUID, String> firstTrackCovers(UUID ownerUserId, List<MusicPlaylist> playlists) {
        // 已有自定义封面的歌单无需回查曲目首图。
        List<UUID> playlistIds = playlists.stream()
                .filter(playlist -> playlist.getCoverFileId() == null)
                .map(MusicPlaylist::getId)
                .toList();
        if (playlistIds.isEmpty()) {
            return Map.of();
        }
        Map<UUID, UUID> firstTrackIds = new LinkedHashMap<>();
        for (int start = 0; start < playlistIds.size(); start += IN_BATCH_SIZE) {
            List<UUID> batch = playlistIds.size() <= IN_BATCH_SIZE
                    ? playlistIds
                    : playlistIds.subList(start, Math.min(start + IN_BATCH_SIZE, playlistIds.size()));
            for (MusicPlaylistItem item : playlistItemRepository.findFirstItemsByOwnerAndPlaylistIds(ownerUserId, batch)) {
                firstTrackIds.putIfAbsent(item.getPlaylistId(), item.getTrackId());
            }
        }
        if (firstTrackIds.isEmpty()) {
            return Map.of();
        }
        Map<UUID, MusicTrack> tracks = findVisibleTracksByIdsInBatches(
                        ownerUserId, sharedVisibility(ownerUserId), new ArrayList<>(firstTrackIds.values()))
                .stream()
                .collect(Collectors.toMap(MusicTrack::getId, Function.identity(), (first, second) -> first));
        Map<UUID, String> covers = new LinkedHashMap<>();
        firstTrackIds.forEach((playlistId, trackId) -> {
            MusicTrack track = tracks.get(trackId);
            if (track != null) {
                covers.put(playlistId, musicLibraryService.toTrackSummaryDto(track, false).coverUrl());
            }
        });
        return covers;
    }

    private String firstTrackCover(UUID ownerUserId, UUID playlistId) {
        return playlistItemRepository
                .findTopByOwnerUserIdAndPlaylistIdOrderBySortOrderAscCreatedAtAsc(ownerUserId, playlistId)
                // 歌单封面同样要认共享曲目：按所有者取不到就会退回默认封面。
                .flatMap(item -> trackRepository
                        .findTracksVisibleToUserByIds(
                                ownerUserId, sharedVisibility(ownerUserId), List.of(item.getTrackId()))
                        .stream()
                        .findFirst())
                .map(track -> musicLibraryService.toTrackSummaryDto(track, false).coverUrl())
                .orElse(null);
    }

    /**
     * 歌单内曲目查询的共享空间范围。
     *
     * @param ownerUserId 当前用户 ID
     * @return 可浏览共享空间时返回 SHARED，否则返回 null
     */
    private SpaceType sharedVisibility(UUID ownerUserId) {
        return sharedSpaceAccessQuery.canBrowse(ownerUserId) ? SpaceType.SHARED : null;
    }

    private MusicPlaylistDto toDto(MusicPlaylist playlist, long itemCount, String fallbackCoverUrl) {
        String coverUrl = fallbackCoverUrl;
        if (playlist.getCoverFileId() != null) {
            String customCoverUrl = musicLibraryService.resolveCoverApiPath(playlist.getCoverFileId());
            if (customCoverUrl != null && !customCoverUrl.isBlank()) {
                coverUrl = customCoverUrl;
            }
        }
        return new MusicPlaylistDto(
                playlist.getId(),
                playlist.getName(),
                playlist.getDescription(),
                playlist.getPlaylistType(),
                playlist.getCoverFileId(),
                coverUrl,
                itemCount,
                playlist.getUpdatedAt()
        );
    }

    private Map<UUID, Long> countItemsByPlaylistIdsInBatches(UUID ownerUserId, List<UUID> playlistIds) {
        Map<UUID, Long> counts = new LinkedHashMap<>();
        for (int start = 0; start < playlistIds.size(); start += IN_BATCH_SIZE) {
            List<UUID> batch = playlistIds.size() <= IN_BATCH_SIZE
                    ? playlistIds
                    : playlistIds.subList(start, Math.min(start + IN_BATCH_SIZE, playlistIds.size()));
            for (Object[] row : playlistItemRepository.countByOwnerUserIdAndPlaylistIdIn(ownerUserId, batch)) {
                counts.put((UUID) row[0], (Long) row[1]);
            }
        }
        return counts;
    }

    private List<MusicTrack> findVisibleTracksByIdsInBatches(
            UUID ownerUserId,
            SpaceType sharedType,
            List<UUID> trackIds
    ) {
        if (trackIds.size() <= IN_BATCH_SIZE) {
            return trackRepository.findTracksVisibleToUserByIds(ownerUserId, sharedType, trackIds);
        }
        List<MusicTrack> result = new ArrayList<>(trackIds.size());
        for (int start = 0; start < trackIds.size(); start += IN_BATCH_SIZE) {
            int end = Math.min(start + IN_BATCH_SIZE, trackIds.size());
            result.addAll(trackRepository.findTracksVisibleToUserByIds(
                    ownerUserId, sharedType, trackIds.subList(start, end)));
        }
        return result;
    }

    private <T> List<T> limitList(List<T> items, int limit, String context) {
        if (items.size() <= limit) {
            return items;
        }
        log.warn("{} 结果集超过安全上限 {}: actual={}", context, limit, items.size());
        return items.subList(0, limit);
    }

    private void recordPlaylistEvent(UUID ownerUserId, MusicPlaylist playlist, SyncAction action) {
        syncEventService.record(
                ownerUserId,
                SyncScope.MUSIC,
                "MUSIC_PLAYLIST",
                playlist.getId() == null ? null : playlist.getId().toString(),
                action,
                playlist.getVersion(),
                Map.of()
        );
    }
}
