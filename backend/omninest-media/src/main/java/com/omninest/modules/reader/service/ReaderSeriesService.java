package com.omninest.modules.reader.service;

import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.common.api.PageClamps;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.domain.ReaderProgress;
import com.omninest.modules.reader.domain.ReaderReadingStatus;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderSeriesDetailDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderSeriesSummaryDto;
import com.omninest.modules.reader.repository.ReaderProgressRepository;
import com.omninest.modules.reader.repository.ReaderSeriesQueryRepository;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 统一阅读系列聚合服务（同时覆盖多册图书与多卷漫画系列）。
 */
@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class ReaderSeriesService {

    private static final int MAX_PREVIEW_COVERS = 3;

    private final ReaderSeriesQueryRepository seriesQueryRepository;
    private final ReaderProgressRepository progressRepository;
    private final ReaderItemService itemService;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final SharedSpaceAccessQuery sharedSpaceAccessQuery;

    /**
     * 将系列名编码为 URL-safe Base64 无损路由键。
     */
    public static String encodeSeriesKey(String seriesName) {
        return Base64.getUrlEncoder()
                .withoutPadding()
                .encodeToString(seriesName.trim().getBytes(StandardCharsets.UTF_8));
    }

    /**
     * 解码 URL-safe Base64 系列键；若非有效 Base64 编码则返回空。
     */
    public static String tryDecodeSeriesKey(String seriesKey) {
        if (seriesKey == null || seriesKey.isBlank()) {
            return null;
        }
        try {
            byte[] bytes = Base64.getUrlDecoder().decode(seriesKey.trim());
            String decoded = new String(bytes, StandardCharsets.UTF_8).trim();
            return decoded.isEmpty() ? null : decoded;
        } catch (IllegalArgumentException ignored) {
            return null;
        }
    }

    private static final int PROGRESS_IN_BATCH_SIZE = 500;

    /**
     * 分页列出用户可见书库中的所有系列卡片（含卷数、完成数、总进度与最多 3 张预览封面）。
     */
    public Page<ReaderSeriesSummaryDto> listSeries(UUID ownerUserId, String query, int page, int size) {
        int safePage = PageClamps.safePage(page);
        int safeSize = PageClamps.safeSize(size);
        boolean sharedVisible = sharedSpaceAccessQuery.canBrowse(ownerUserId);
        ReaderSeriesQueryRepository.PagedSeriesKeys pagedKeys = seriesQueryRepository.findPagedSeriesKeys(
                ownerUserId, sharedVisible, query, safePage, safeSize);
        if (pagedKeys.keys().isEmpty()) {
            return new PageImpl<>(List.of(), PageRequest.of(safePage, safeSize), pagedKeys.total());
        }

        List<ReaderItem> items = seriesQueryRepository.findVisibleItemsBySeriesKeys(
                ownerUserId, sharedVisible, pagedKeys.keys());
        Map<String, List<ReaderItem>> grouped = new LinkedHashMap<>();
        for (String key : pagedKeys.keys()) {
            grouped.put(key, new ArrayList<>());
        }
        for (ReaderItem item : items) {
            String name = ReaderMetadataService.seriesName(item);
            if (name == null || name.isBlank()) {
                continue;
            }
            List<ReaderItem> bucket = grouped.get(name.trim().toLowerCase(Locale.ROOT));
            if (bucket != null) {
                bucket.add(item);
            }
        }

        // 按 500 条分片查询进度，避免超大系列单次触发无界 IN 参数列表。
        List<UUID> pageItemIds = items.stream().map(ReaderItem::getId).toList();
        Map<UUID, ReaderProgress> progressMap = loadProgressMapInBatches(ownerUserId, pageItemIds);

        List<ReaderSeriesSummaryDto> summaries = new ArrayList<>(pagedKeys.keys().size());
        for (List<ReaderItem> volumes : grouped.values()) {
            if (volumes.isEmpty()) {
                continue;
            }
            ReaderItem first = volumes.getFirst();
            String displayName = ReaderMetadataService.seriesName(first);
            if (displayName == null || displayName.isBlank()) {
                continue;
            }
            String author = volumes.stream()
                    .map(ReaderItem::getAuthorName)
                    .filter(a -> a != null && !a.isBlank())
                    .findFirst()
                    .orElse(null);
            summaries.add(buildSummary(displayName, author, volumes, progressMap));
        }

        return new PageImpl<>(summaries, PageRequest.of(safePage, safeSize), pagedKeys.total());
    }

    private Map<UUID, ReaderProgress> loadProgressMapInBatches(UUID ownerUserId, List<UUID> itemIds) {
        if (itemIds.isEmpty()) {
            return Map.of();
        }
        Map<UUID, ReaderProgress> progressMap = new LinkedHashMap<>();
        for (int start = 0; start < itemIds.size(); start += PROGRESS_IN_BATCH_SIZE) {
            int end = Math.min(start + PROGRESS_IN_BATCH_SIZE, itemIds.size());
            List<ReaderProgress> batch = progressRepository.findByOwnerUserIdAndReaderItemIdIn(
                    ownerUserId, itemIds.subList(start, end));
            for (ReaderProgress progress : batch) {
                progressMap.putIfAbsent(progress.getReaderItemId(), progress);
            }
        }
        return progressMap;
    }

    /**
     * 获取指定系列的完整分卷列表与一键续读下一卷 ID。
     */
    public ReaderSeriesDetailDto getSeriesDetail(UUID ownerUserId, String seriesKey, String rawName) {
        String resolvedName = (rawName != null && !rawName.isBlank())
                ? rawName.trim()
                : tryDecodeSeriesKey(seriesKey);
        if (resolvedName == null || resolvedName.isBlank()) {
            resolvedName = seriesKey == null ? "" : seriesKey.trim();
        }
        if (resolvedName.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "系列标识不能为空");
        }
        boolean sharedVisible = sharedSpaceAccessQuery.canBrowse(ownerUserId);
        List<ReaderItem> volumes = seriesQueryRepository.findVisibleVolumesBySeriesName(
                ownerUserId, sharedVisible, resolvedName);
        if (volumes.isEmpty() && seriesKey != null && !seriesKey.equals(resolvedName)) {
            volumes = seriesQueryRepository.findVisibleVolumesBySeriesName(
                    ownerUserId, sharedVisible, seriesKey.trim());
        }
        if (volumes.isEmpty()) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "未找到该系列或无权访问");
        }

        List<UUID> itemIds = volumes.stream().map(ReaderItem::getId).toList();
        Set<UUID> bookshelfIds = itemService.bookshelfItemIds(ownerUserId, itemIds);
        Map<UUID, List<UUID>> collectionIdsMap = itemService.collectionIdsByItem(ownerUserId, itemIds);
        List<UUID> fileNodeIds = volumes.stream()
                .map(ReaderItem::getFileNodeId)
                .filter(Objects::nonNull)
                .distinct()
                .toList();
        Map<UUID, String> spaceTypeMap = fileNodeIds.isEmpty()
                ? Map.of()
                : fileMetadataQueryService.findAllByIds(fileNodeIds).stream()
                        .collect(Collectors.toMap(FileDescriptor::id, f -> f.spaceType().getValue()));
        Map<UUID, ReaderProgress> progressMap = progressRepository
                .findByOwnerUserIdAndReaderItemIdIn(ownerUserId, itemIds)
                .stream()
                .collect(Collectors.toMap(ReaderProgress::getReaderItemId, p -> p, (a, b) -> a));

        List<ReaderItemDto> volumeDtos = volumes.stream()
                .map(item -> itemService.toDto(
                        item, bookshelfIds.contains(item.getId()), spaceTypeMap, progressMap, collectionIdsMap))
                .toList();

        String canonicalName = ReaderMetadataService.seriesName(volumes.getFirst());
        if (canonicalName == null || canonicalName.isBlank()) {
            canonicalName = resolvedName;
        }
        String author = volumes.stream()
                .map(ReaderItem::getAuthorName)
                .filter(a -> a != null && !a.isBlank())
                .findFirst()
                .orElse(null);
        ReaderSeriesSummaryDto summary = buildSummary(canonicalName, author, volumes, progressMap);
        UUID nextVolumeItemId = resolveNextVolumeId(volumes, progressMap);

        return new ReaderSeriesDetailDto(
                summary.seriesKey(),
                summary.seriesName(),
                summary.authorName(),
                summary.contentKind(),
                summary.volumeCount(),
                summary.completedVolumeCount(),
                summary.aggregateProgress(),
                nextVolumeItemId,
                volumeDtos
        );
    }

    private ReaderSeriesSummaryDto buildSummary(
            String displayName,
            String authorName,
            List<ReaderItem> volumes,
            Map<UUID, ReaderProgress> progressMap
    ) {
        int completedCount = 0;
        double progressSum = 0.0;
        Instant lastReadAt = null;
        List<String> covers = new ArrayList<>(MAX_PREVIEW_COVERS);
        for (ReaderItem volume : volumes) {
            ReaderProgress p = progressMap.get(volume.getId());
            String status = ReaderReadingStatus.effectiveStatus(p);
            if (ReaderReadingStatus.COMPLETED.equals(status)) {
                completedCount++;
                progressSum += 1.0;
            } else if (p != null && p.getProgressPercent() != null) {
                progressSum += Math.max(0.0, Math.min(1.0, p.getProgressPercent().doubleValue()));
            }
            if (p != null && p.getUpdatedAt() != null
                    && (lastReadAt == null || p.getUpdatedAt().isAfter(lastReadAt))) {
                lastReadAt = p.getUpdatedAt();
            }
            if (covers.size() < MAX_PREVIEW_COVERS) {
                String cover = ReaderMetadataService.visibleCoverUrl(volume);
                if (cover != null && cover.startsWith("/api/v1/reader/items/")
                        && volume.getCoverFileId() != null) {
                    cover = cover + (cover.contains("?") ? "&v=" : "?v=") + volume.getCoverFileId();
                }
                if (cover != null && !cover.isBlank()) {
                    covers.add(cover);
                }
            }
        }
        String contentKind = volumes.stream().anyMatch(v -> "COMIC".equalsIgnoreCase(v.getContentKind()))
                ? "COMIC"
                : "TEXT";
        double aggregateProgress = volumes.isEmpty() ? 0.0 : progressSum / volumes.size();
        return new ReaderSeriesSummaryDto(
                encodeSeriesKey(displayName),
                displayName,
                authorName,
                contentKind,
                volumes.size(),
                completedCount,
                aggregateProgress,
                covers,
                lastReadAt
        );
    }

    /**
     * 智能推荐一键续读目标卷：
     * 1. 优先最近读过且仍处于 READING 状态的卷；
     * 2. 否则按卷序取第一本未读卷（UNREAD）；
     * 3. 全部读完时回落到第一卷方便重温。
     */
    private UUID resolveNextVolumeId(List<ReaderItem> volumes, Map<UUID, ReaderProgress> progressMap) {
        ReaderItem latestReading = null;
        Instant latestReadingAt = null;
        for (ReaderItem volume : volumes) {
            ReaderProgress p = progressMap.get(volume.getId());
            if (ReaderReadingStatus.READING.equals(ReaderReadingStatus.effectiveStatus(p))) {
                Instant updated = p != null ? p.getUpdatedAt() : null;
                if (latestReading == null
                        || (updated != null && (latestReadingAt == null || updated.isAfter(latestReadingAt)))) {
                    latestReading = volume;
                    latestReadingAt = updated;
                }
            }
        }
        if (latestReading != null) {
            return latestReading.getId();
        }
        for (ReaderItem volume : volumes) {
            ReaderProgress p = progressMap.get(volume.getId());
            if (ReaderReadingStatus.UNREAD.equals(ReaderReadingStatus.effectiveStatus(p))) {
                return volume.getId();
            }
        }
        return volumes.isEmpty() ? null : volumes.getFirst().getId();
    }
}
