package com.omninest.modules.file.service;

import com.omninest.common.api.PageClamps;
import com.omninest.common.api.PageResponse;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.dto.BatchItemResult;
import com.omninest.modules.file.dto.DuplicateFileGroupDto;
import com.omninest.modules.file.dto.DuplicateFileItemDto;
import com.omninest.modules.file.repository.DuplicateFileNodeProjection;
import com.omninest.modules.file.repository.DuplicateGroupProjection;
import com.omninest.modules.file.repository.DuplicateShaCountProjection;
import com.omninest.modules.file.repository.FileMetricsRepository;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 重复文件分组查询与安全批量移入回收站服务。
 *
 * <p>独立承载重复文件分组分页及清理安全校验，避免继续膨胀 {@link FileQueryService}。</p>
 *
 * @author OmniNest
 */
@Service
@RequiredArgsConstructor
public class FileDuplicateService {

    /** 单次安全移入回收站允许的文件数量上限，与 BatchFileOperationRequest 保持一致。 */
    private static final int MAX_TRASH_BATCH_SIZE = 200;

    private final FileMetricsRepository fileMetricsRepository;
    private final FileQueryService fileQueryService;

    /**
     * 分页查询当前用户个人空间的重复文件分组明细。
     *
     * <p>分组按可释放字节降序、SHA-256 升序排列；组内文件按创建时间升序、节点 ID 升序排列，
     * 每组最早创建的一份标记 {@code recommendedKeep = true}。</p>
     *
     * @param ownerUserId 当前用户 ID
     * @param page 页码（从 0 开始）
     * @param size 每页分组数
     * @return 重复文件分组分页结果
     */
    @Transactional(readOnly = true)
    public PageResponse<DuplicateFileGroupDto> listDuplicateGroups(UUID ownerUserId, int page, int size) {
        int safePage = PageClamps.safePage(page);
        int safeSize = PageClamps.safeSize(size);
        long totalGroups = fileMetricsRepository.countPersonalDuplicateGroups(ownerUserId);
        if (totalGroups <= 0) {
            return PageResponse.of(List.of(), safePage, safeSize, 0L);
        }
        long offset = (long) safePage * safeSize;
        List<DuplicateGroupProjection> groups = fileMetricsRepository.findPersonalDuplicateGroups(
                ownerUserId,
                safeSize,
                offset
        );
        if (groups.isEmpty()) {
            return PageResponse.of(List.of(), safePage, safeSize, totalGroups);
        }
        List<String> sha256List = groups.stream()
                .map(DuplicateGroupProjection::getSha256)
                .toList();
        List<DuplicateFileNodeProjection> nodes = fileMetricsRepository.findPersonalDuplicateFilesBySha256In(
                ownerUserId,
                sha256List
        );
        Map<String, List<DuplicateFileItemDto>> itemsBySha = new LinkedHashMap<>();
        for (DuplicateFileNodeProjection node : nodes) {
            List<DuplicateFileItemDto> bucket = itemsBySha.computeIfAbsent(
                    node.getSha256(),
                    ignored -> new ArrayList<>()
            );
            boolean recommendedKeep = bucket.isEmpty();
            bucket.add(new DuplicateFileItemDto(
                    node.getId(),
                    node.getParentId(),
                    node.getName(),
                    node.getNormalizedPath(),
                    node.getMimeType(),
                    node.getSizeBytes(),
                    node.getCreatedAt(),
                    node.getUpdatedAt(),
                    recommendedKeep
            ));
        }
        List<DuplicateFileGroupDto> content = groups.stream()
                .map(group -> new DuplicateFileGroupDto(
                        group.getSha256(),
                        group.getFileCount(),
                        group.getSingleFileBytes(),
                        group.getReclaimableBytes(),
                        List.copyOf(itemsBySha.getOrDefault(group.getSha256(), List.of()))
                ))
                .toList();
        return PageResponse.of(content, safePage, safeSize, totalGroups);
    }

    /**
     * 安全批量将重复文件移入回收站。
     *
     * <p>强校验全部目标节点均为当前用户个人空间的活跃非派生文件且具服务端 SHA-256，
     * 并确保涉及的每个重复分组在本次删除后至少保留 1 份，校验通过后委派
     * {@link FileQueryService#batchDeleteNodes(UUID, List)} 执行软删除。</p>
     *
     * @param ownerUserId 当前用户 ID
     * @param fileIds 待移入回收站的文件节点 ID 列表
     * @return 逐项删除结果
     */
    @Transactional
    public List<BatchItemResult> trashDuplicates(UUID ownerUserId, List<UUID> fileIds) {
        if (fileIds == null || fileIds.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "请选择要清理的重复文件");
        }
        List<UUID> safeIds = fileIds.stream()
                .filter(Objects::nonNull)
                .distinct()
                .toList();
        if (safeIds.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "请选择要清理的重复文件");
        }
        if (safeIds.size() > MAX_TRASH_BATCH_SIZE) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "单次最多清理 200 个重复文件");
        }
        List<DuplicateFileNodeProjection> initialCandidates = fileMetricsRepository
                .findActivePersonalHashedFilesByIds(ownerUserId, safeIds);
        if (initialCandidates.size() != safeIds.size()) {
            throw new BusinessException(
                    ErrorCode.PARAM_ERROR,
                    "仅支持清理当前用户个人空间中具备校验和的活跃非派生文件"
            );
        }
        // 按排序后的 (ownerUserId + ":" + sha256) 逐组加事务级咨询锁，避免并发清理 TOCTOU 竞态与死锁。
        List<String> sortedLockKeys = initialCandidates.stream()
                .map(candidate -> ownerUserId + ":" + candidate.getSha256())
                .distinct()
                .sorted()
                .toList();
        for (String lockKey : sortedLockKeys) {
            fileMetricsRepository.lockDuplicateGroup(lockKey);
        }
        List<DuplicateFileNodeProjection> candidates = fileMetricsRepository
                .findActivePersonalHashedFilesByIds(ownerUserId, safeIds);
        if (candidates.size() != safeIds.size()) {
            throw new BusinessException(
                    ErrorCode.PARAM_ERROR,
                    "仅支持清理当前用户个人空间中具备校验和的活跃非派生文件"
            );
        }
        Map<String, Long> deleteCountBySha = new LinkedHashMap<>();
        for (DuplicateFileNodeProjection candidate : candidates) {
            deleteCountBySha.merge(candidate.getSha256(), 1L, Long::sum);
        }
        Map<String, Long> totalCountBySha = new LinkedHashMap<>();
        for (DuplicateShaCountProjection row : fileMetricsRepository.countActivePersonalFilesBySha256In(
                ownerUserId, deleteCountBySha.keySet())) {
            totalCountBySha.put(row.getSha256(), row.getTotalCount());
        }
        for (Map.Entry<String, Long> entry : deleteCountBySha.entrySet()) {
            long totalCount = totalCountBySha.getOrDefault(entry.getKey(), 0L);
            if (totalCount - entry.getValue() < 1L) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "每组重复文件至少需保留 1 份");
            }
        }
        return fileQueryService.batchDeleteNodes(ownerUserId, safeIds);
    }
}
