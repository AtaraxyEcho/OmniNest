package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileDeletionService;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.reader.domain.ReaderCollectionItem;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.domain.ReaderItemSource;
import com.omninest.modules.reader.domain.ReaderProgress;
import com.omninest.modules.reader.domain.ReaderReadingStatus;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateCandidateDto;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateGroupDto;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateMergeRequest;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateMergeResultDto;
import com.omninest.modules.reader.repository.ReaderAnnotationRepository;
import com.omninest.modules.reader.repository.ReaderBookmarkRepository;
import com.omninest.modules.reader.repository.ReaderCollectionItemRepository;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import com.omninest.modules.reader.repository.ReaderItemSourceRepository;
import com.omninest.modules.reader.repository.ReaderNoteRepository;
import com.omninest.modules.reader.repository.ReaderProgressRepository;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 语义重复书审计与合并治理服务（跨格式/跨版本 ISBN 与 归一化标题+作者分组，安全迁移批注/书签/笔记/书单）。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class ReaderDuplicateService {

    private static final int MAX_SCAN_ITEMS = 2000;

    private final ReaderItemRepository itemRepository;
    private final ReaderItemSourceRepository sourceRepository;
    private final ReaderProgressRepository progressRepository;
    private final ReaderAnnotationRepository annotationRepository;
    private final ReaderBookmarkRepository bookmarkRepository;
    private final ReaderNoteRepository noteRepository;
    private final ReaderCollectionItemRepository collectionItemRepository;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final ReaderItemService readerItemService;
    private final FileDeletionService fileDeletionService;
    private final TransactionTemplate transactionTemplate;

    @Autowired
    public ReaderDuplicateService(
            ReaderItemRepository itemRepository,
            ReaderItemSourceRepository sourceRepository,
            ReaderProgressRepository progressRepository,
            ReaderAnnotationRepository annotationRepository,
            ReaderBookmarkRepository bookmarkRepository,
            ReaderNoteRepository noteRepository,
            ReaderCollectionItemRepository collectionItemRepository,
            FileMetadataQueryService fileMetadataQueryService,
            ReaderItemService readerItemService,
            FileDeletionService fileDeletionService,
            TransactionTemplate transactionTemplate
    ) {
        this.itemRepository = itemRepository;
        this.sourceRepository = sourceRepository;
        this.progressRepository = progressRepository;
        this.annotationRepository = annotationRepository;
        this.bookmarkRepository = bookmarkRepository;
        this.noteRepository = noteRepository;
        this.collectionItemRepository = collectionItemRepository;
        this.fileMetadataQueryService = fileMetadataQueryService;
        this.readerItemService = readerItemService;
        this.fileDeletionService = fileDeletionService;
        this.transactionTemplate = transactionTemplate;
    }

    ReaderDuplicateService(
            ReaderItemRepository itemRepository,
            ReaderProgressRepository progressRepository,
            ReaderAnnotationRepository annotationRepository,
            ReaderBookmarkRepository bookmarkRepository,
            ReaderCollectionItemRepository collectionItemRepository,
            FileMetadataQueryService fileMetadataQueryService,
            ReaderItemService readerItemService
    ) {
        this(itemRepository, null, progressRepository, annotationRepository, bookmarkRepository, null,
                collectionItemRepository, fileMetadataQueryService, readerItemService, null, null);
    }

    /**
     * 扫描当前用户可管理的书目，识别精确 ISBN 重复与归一化「书名 + 作者」疑似重复组。
     */
    @Transactional(readOnly = true)
    public List<ReaderDuplicateGroupDto> scanDuplicates(UUID operatorUserId) {
        List<ReaderItem> items = itemRepository.findVisibleItemsPage(
                operatorUserId,
                null,
                "",
                "",
                "",
                false,
                PageRequest.of(0, MAX_SCAN_ITEMS)
        ).getContent();
        if (items.size() < 2) {
            return List.of();
        }

        List<UUID> itemIds = items.stream().map(ReaderItem::getId).toList();
        List<UUID> fileIds = items.stream().map(ReaderItem::getFileNodeId).filter(Objects::nonNull).distinct().toList();
        Map<UUID, FileDescriptor> fileMap = fileIds.isEmpty()
                ? Map.of()
                : fileMetadataQueryService.findByIdIn(fileIds);
        Map<UUID, ReaderProgress> progressMap = progressRepository
                .findByOwnerUserIdAndReaderItemIdIn(operatorUserId, itemIds)
                .stream()
                .collect(Collectors.toMap(ReaderProgress::getReaderItemId, p -> p, (a, b) -> a));
        Map<UUID, Long> annotationCounts = new HashMap<>();
        for (ReaderAnnotationRepository.ItemCountProjection row :
                annotationRepository.countByOwnerAndItemIds(operatorUserId, itemIds)) {
            annotationCounts.put(row.getItemId(), row.getTotal());
        }
        Map<UUID, Long> bookmarkCounts = new HashMap<>();
        for (ReaderBookmarkRepository.ItemCountProjection row :
                bookmarkRepository.countByOwnerAndItemIds(operatorUserId, itemIds)) {
            bookmarkCounts.put(row.getItemId(), row.getTotal());
        }

        List<ReaderDuplicateGroupDto> groups = new ArrayList<>();
        Set<UUID> alreadyGrouped = new HashSet<>();

        // 1. 精确 ISBN 重复组
        Map<String, List<ReaderItem>> byIsbn = new LinkedHashMap<>();
        for (ReaderItem item : items) {
            String isbn = normalizeIsbn(extractIsbn(item));
            if (isbn != null) {
                byIsbn.computeIfAbsent(isbn, ignored -> new ArrayList<>()).add(item);
            }
        }
        for (Map.Entry<String, List<ReaderItem>> entry : byIsbn.entrySet()) {
            if (entry.getValue().size() < 2) {
                continue;
            }
            List<ReaderItem> matched = entry.getValue();
            matched.forEach(item -> alreadyGrouped.add(item.getId()));
            groups.add(toGroup(
                    "isbn:" + entry.getKey(),
                    "ISBN",
                    matched.getFirst().getTitle() + " (ISBN " + entry.getKey() + ")",
                    matched,
                    fileMap,
                    progressMap,
                    annotationCounts,
                    bookmarkCounts
            ));
        }

        // 2. 归一化书名 + 归一化作者重复组（跳过已在 ISBN 组中的条目）
        Map<String, List<ReaderItem>> byTitleAuthor = new LinkedHashMap<>();
        for (ReaderItem item : items) {
            if (alreadyGrouped.contains(item.getId())) {
                continue;
            }
            String normTitle = normalizeKey(item.getTitle());
            if (normTitle.length() < 2) {
                continue;
            }
            String normAuthor = normalizeKey(item.getAuthorName());
            String compositeKey = normTitle + "|" + normAuthor;
            byTitleAuthor.computeIfAbsent(compositeKey, ignored -> new ArrayList<>()).add(item);
        }
        for (Map.Entry<String, List<ReaderItem>> entry : byTitleAuthor.entrySet()) {
            if (entry.getValue().size() < 2) {
                continue;
            }
            List<ReaderItem> matched = entry.getValue();
            String label = matched.getFirst().getTitle();
            if (matched.getFirst().getAuthorName() != null && !matched.getFirst().getAuthorName().isBlank()) {
                label = label + " · " + matched.getFirst().getAuthorName();
            }
            groups.add(toGroup(
                    "title:" + entry.getKey(),
                    "TITLE_AUTHOR",
                    label,
                    matched,
                    fileMap,
                    progressMap,
                    annotationCounts,
                    bookmarkCounts
            ));
        }

        return groups;
    }

    /**
     * 合并指定重复组：在单事务内完成批注/书签/笔记/书单迁移与书库条目摘除；
     * 若勾选删除冗余源文件，则在事务提交后触发异步永久删文件，避免嵌套 REQUIRES_NEW 事务与连接池自死锁。
     */
    public ReaderDuplicateMergeResultDto mergeDuplicates(
            UUID operatorUserId,
            ReaderDuplicateMergeRequest request
    ) {
        if (request == null || request.keepItemId() == null
                || request.removeItemIds() == null || request.removeItemIds().isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "请指定要保留和要移除的条目");
        }
        UUID keepItemId = request.keepItemId();
        List<UUID> removeIds = request.removeItemIds().stream()
                .filter(Objects::nonNull)
                .filter(id -> !id.equals(keepItemId))
                .distinct()
                .toList();
        if (removeIds.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "待移除列表不能仅包含保留条目");
        }
        if (removeIds.size() > 50) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "单次最多合并 50 条重复记录");
        }

        boolean migrate = request.migrateAnnotationsAndBookmarks() == null
                || request.migrateAnnotationsAndBookmarks();
        boolean deleteSourceFiles = Boolean.TRUE.equals(request.deleteSourceFiles());
        List<UUID> sourceFileIdsToPurge = new ArrayList<>();

        ReaderDuplicateMergeResultDto result = transactionTemplate != null
                ? transactionTemplate.execute(status -> executeMergeInTransaction(
                        operatorUserId, keepItemId, removeIds, migrate, deleteSourceFiles, sourceFileIdsToPurge))
                : executeMergeInTransaction(
                        operatorUserId, keepItemId, removeIds, migrate, deleteSourceFiles, sourceFileIdsToPurge);

        // 永久删文件内部使用 REQUIRES_NEW，必须在数据库迁移事务提交之后在事务外触发。
        if (deleteSourceFiles && !sourceFileIdsToPurge.isEmpty() && fileDeletionService != null) {
            List<UUID> distinctFiles = new ArrayList<>(new LinkedHashSet<>(sourceFileIdsToPurge));
            fileDeletionService.deletePermanentlyBatch(operatorUserId, distinctFiles, true, List.of());
        }
        return result;
    }

    private ReaderDuplicateMergeResultDto executeMergeInTransaction(
            UUID operatorUserId,
            UUID keepItemId,
            List<UUID> removeIds,
            boolean migrate,
            boolean deleteSourceFiles,
            List<UUID> sourceFileIdsToPurge
    ) {
        readerItemService.requireItem(operatorUserId, keepItemId);
        Map<UUID, ReaderItem> removableById = new LinkedHashMap<>();
        for (UUID removeId : removeIds) {
            ReaderItem owned = readerItemService.requireOwnedItem(operatorUserId, removeId);
            if (owned != null) {
                removableById.put(removeId, owned);
            }
        }

        // 共享空间副本若存在其他成员的进度/批注/书签/笔记，阻止误删以免清空家庭成员数据。
        boolean hasOtherMemberData =
                progressRepository.countByReaderItemIdInAndOwnerUserIdNot(removeIds, operatorUserId) > 0
                || annotationRepository.countByReaderItemIdInAndOwnerUserIdNot(removeIds, operatorUserId) > 0
                || bookmarkRepository.countByReaderItemIdInAndOwnerUserIdNot(removeIds, operatorUserId) > 0
                || (noteRepository != null
                        && noteRepository.countByReaderItemIdInAndOwnerUserIdNot(removeIds, operatorUserId) > 0);
        if (hasOtherMemberData) {
            throw new BusinessException(
                    ErrorCode.CONFLICT,
                    "待移除的副本包含其他共享空间成员的阅读记录或批注，请保留该版本或先移回个人空间后再合并");
        }

        int migratedAnnotations = 0;
        int migratedBookmarks = 0;
        int migratedCollections = 0;

        if (migrate) {
            migratedAnnotations = annotationRepository.reassignItemForOwner(operatorUserId, keepItemId, removeIds);
            migratedBookmarks = bookmarkRepository.reassignItemForOwner(operatorUserId, keepItemId, removeIds);
            if (noteRepository != null) {
                noteRepository.reassignItemForOwner(operatorUserId, keepItemId, removeIds);
            }
            List<ReaderCollectionItem> oldMappings = collectionItemRepository
                    .findByOwnerUserIdAndReaderItemIdIn(operatorUserId, removeIds);
            Set<UUID> keepCollections = collectionItemRepository
                    .findByOwnerUserIdAndReaderItemIdIn(operatorUserId, List.of(keepItemId))
                    .stream()
                    .map(ReaderCollectionItem::getCollectionId)
                    .collect(Collectors.toSet());
            for (ReaderCollectionItem mapping : oldMappings) {
                if (keepCollections.add(mapping.getCollectionId())) {
                    ReaderCollectionItem copy = new ReaderCollectionItem();
                    copy.setCollectionId(mapping.getCollectionId());
                    copy.setOwnerUserId(operatorUserId);
                    copy.setReaderItemId(keepItemId);
                    copy.setSortOrder(mapping.getSortOrder());
                    collectionItemRepository.save(copy);
                    migratedCollections++;
                }
            }
        }

        // 合并多卷漫画时同时收集各分卷 ReaderItemSource 关联的源文件，避免删除重复条目后分卷原文件成为孤儿。
        Set<UUID> keepProtectedFileIds = new HashSet<>();
        ReaderItem keepItem = readerItemService.requireItem(operatorUserId, keepItemId);
        if (keepItem != null && keepItem.getFileNodeId() != null) {
            keepProtectedFileIds.add(keepItem.getFileNodeId());
        }
        Map<UUID, List<UUID>> extraSourceFileIdsByItem = new HashMap<>();
        if (deleteSourceFiles && sourceRepository != null) {
            for (ReaderItemSource keepSource : sourceRepository.findByReaderItemId(keepItemId)) {
                if (keepSource.getFileNodeId() != null) {
                    keepProtectedFileIds.add(keepSource.getFileNodeId());
                }
            }
            for (ReaderItemSource removeSource : sourceRepository.findByReaderItemIdIn(removeIds)) {
                if (removeSource.getFileNodeId() != null
                        && !keepProtectedFileIds.contains(removeSource.getFileNodeId())) {
                    extraSourceFileIdsByItem
                            .computeIfAbsent(removeSource.getReaderItemId(), ignored -> new ArrayList<>())
                            .add(removeSource.getFileNodeId());
                }
            }
        }

        Set<UUID> queuedPurgeIds = new LinkedHashSet<>(sourceFileIdsToPurge);
        for (UUID removeId : removeIds) {
            ReaderItem removable = removableById.get(removeId);
            if (deleteSourceFiles && removable != null) {
                if (removable.getFileNodeId() != null
                        && !keepProtectedFileIds.contains(removable.getFileNodeId())
                        && queuedPurgeIds.add(removable.getFileNodeId())) {
                    sourceFileIdsToPurge.add(removable.getFileNodeId());
                }
                for (UUID volumeFileId : extraSourceFileIdsByItem.getOrDefault(removeId, List.of())) {
                    if (queuedPurgeIds.add(volumeFileId)) {
                        sourceFileIdsToPurge.add(volumeFileId);
                    }
                }
            }
            // 先同步摘除书库条目与派生资产，源文件清理在事务提交后于外部统一执行。
            readerItemService.deleteItem(operatorUserId, removeId, false);
        }

        log.info("合并重复阅读条目: userId={}, keepItemId={}, removed={}, migratedAnnotations={}, migratedBookmarks={}, migratedCollections={}",
                operatorUserId, keepItemId, removeIds.size(), migratedAnnotations, migratedBookmarks, migratedCollections);
        return new ReaderDuplicateMergeResultDto(
                keepItemId,
                removeIds,
                migratedAnnotations,
                migratedBookmarks,
                migratedCollections
        );
    }

    private ReaderDuplicateGroupDto toGroup(
            String key,
            String reason,
            String label,
            List<ReaderItem> matched,
            Map<UUID, FileDescriptor> fileMap,
            Map<UUID, ReaderProgress> progressMap,
            Map<UUID, Long> annotationCounts,
            Map<UUID, Long> bookmarkCounts
    ) {
        List<ReaderDuplicateCandidateDto> candidates = matched.stream()
                .map(item -> {
                    FileDescriptor file = item.getFileNodeId() == null ? null : fileMap.get(item.getFileNodeId());
                    ReaderProgress progress = progressMap.get(item.getId());
                    double pct = progress != null && progress.getProgressPercent() != null
                            ? progress.getProgressPercent().doubleValue()
                            : 0.0;
                    String status = progress != null && progress.getReadingStatus() != null
                            ? progress.getReadingStatus()
                            : ReaderReadingStatus.UNREAD;
                    return new ReaderDuplicateCandidateDto(
                            item.getId(),
                            item.getTitle(),
                            item.getAuthorName(),
                            item.getItemType(),
                            item.getContentKind(),
                            file != null ? file.spaceType().getValue() : "PERSONAL",
                            file != null ? file.sizeBytes() : 0L,
                            pct,
                            status,
                            annotationCounts.getOrDefault(item.getId(), 0L),
                            bookmarkCounts.getOrDefault(item.getId(), 0L),
                            item.getUpdatedAt()
                    );
                })
                .sorted(Comparator
                        .comparingLong((ReaderDuplicateCandidateDto c) -> c.annotationCount() + c.bookmarkCount())
                        .reversed()
                        .thenComparing(Comparator.comparingDouble(ReaderDuplicateCandidateDto::progressPercent).reversed())
                        .thenComparing(Comparator.comparingLong(ReaderDuplicateCandidateDto::fileSizeBytes).reversed()))
                .toList();
        return new ReaderDuplicateGroupDto(key, reason, label, candidates);
    }

    private static String extractIsbn(ReaderItem item) {
        if (item.getExternalIds() == null) {
            return null;
        }
        Object raw = item.getExternalIds().get("isbn");
        return raw == null ? null : raw.toString();
    }

    static String normalizeIsbn(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String digits = raw.replaceAll("[^0-9Xx]", "").toUpperCase(Locale.ROOT);
        return (digits.length() == 10 || digits.length() == 13) ? digits : null;
    }

    static String normalizeKey(String raw) {
        if (raw == null || raw.isBlank()) {
            return "";
        }
        String cleaned = raw.trim().toLowerCase(Locale.ROOT);
        cleaned = cleaned.replaceAll("\\s*[（(][^）)]{0,40}[）)]\\s*", " ");
        cleaned = cleaned.replaceAll("\\s*\\[[^\\]]{0,40}\\]\\s*", " ");
        cleaned = cleaned.replaceAll("[\\p{Punct}\\p{IsPunctuation}\\s]+", "");
        return cleaned;
    }
}
