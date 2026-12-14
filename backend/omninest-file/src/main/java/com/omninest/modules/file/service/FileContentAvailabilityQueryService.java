package com.omninest.modules.file.service;

import com.omninest.modules.file.domain.FileContentRef;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.repository.FileContentRefRepository;
import com.omninest.modules.file.repository.StorageLocationRepository;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 向业务模块提供文件内容可用性与存储源类型批量查询，避免业务模块直接依赖 File Repository。
 */
@Service
public class FileContentAvailabilityQueryService {
    private final FileContentRefRepository fileContentRefRepository;
    private final StorageLocationRepository storageLocationRepository;

    @Autowired
    public FileContentAvailabilityQueryService(
            FileContentRefRepository fileContentRefRepository,
            StorageLocationRepository storageLocationRepository
    ) {
        this.fileContentRefRepository = fileContentRefRepository;
        this.storageLocationRepository = storageLocationRepository;
    }

    /** 兼容旧单测的单参构造器。 */
    public FileContentAvailabilityQueryService(FileContentRefRepository fileContentRefRepository) {
        this(fileContentRefRepository, null);
    }

    /**
     * 批量查询文件节点的内容可用状态。
     *
     * @param fileNodeIds 文件节点标识
     * @return 文件节点标识到可用状态的映射
     */
    @Transactional(readOnly = true)
    public Map<UUID, String> findAvailabilityByFileNodeIds(Collection<UUID> fileNodeIds) {
        var distinctIds = fileNodeIds.stream().filter(Objects::nonNull).distinct().toList();
        if (distinctIds.isEmpty()) {
            return Map.of();
        }
        return fileContentRefRepository.findByFileNodeIdIn(distinctIds).stream()
                .collect(Collectors.toUnmodifiableMap(
                        FileContentRef::getFileNodeId,
                        FileContentRef::getAvailabilityStatus,
                        (left, right) -> left
                ));
    }

    /**
     * 批量查询文件节点的存储源类型（{@code MANAGED} / {@code LOCAL_FILESYSTEM} / {@code S3_EXTERNAL} / {@code RCLONE_EXTERNAL}）。
     *
     * <p>已原地晋升到受管存储（{@code promotedToManaged = true}）或无外部引用的节点统一返回 {@code MANAGED}。</p>
     *
     * @param fileNodeIds 文件节点标识集合
     * @return 文件节点 ID 到存储源类型编码的映射
     */
    @Transactional(readOnly = true)
    public Map<UUID, String> findStorageSourceKindsByFileNodeIds(Collection<UUID> fileNodeIds) {
        if (storageLocationRepository == null || fileNodeIds == null || fileNodeIds.isEmpty()) {
            return Map.of();
        }
        List<UUID> distinctIds = fileNodeIds.stream().filter(Objects::nonNull).distinct().toList();
        if (distinctIds.isEmpty()) {
            return Map.of();
        }
        List<FileContentRef> refs = fileContentRefRepository.findByFileNodeIdIn(distinctIds);
        if (refs.isEmpty()) {
            return Map.of();
        }
        List<UUID> locationIds = refs.stream()
                .filter(ref -> !ref.isPromotedToManaged())
                .map(FileContentRef::getStorageLocationId)
                .filter(Objects::nonNull)
                .distinct()
                .toList();
        Map<UUID, String> providerByLocationId = locationIds.isEmpty()
                ? Map.of()
                : storageLocationRepository.findAllById(locationIds).stream()
                        .collect(Collectors.toMap(
                                StorageLocation::getId,
                                StorageLocation::getProviderType,
                                (left, right) -> left
                        ));
        Map<UUID, String> result = new LinkedHashMap<>();
        for (FileContentRef ref : refs) {
            if (ref.isPromotedToManaged()) {
                result.put(ref.getFileNodeId(), "MANAGED");
            } else {
                String provider = providerByLocationId.getOrDefault(ref.getStorageLocationId(), "LOCAL_FILESYSTEM");
                result.put(ref.getFileNodeId(), provider);
            }
        }
        return Map.copyOf(result);
    }
}
