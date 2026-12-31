package com.omninest.modules.reader.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.reader.dto.ReaderDtos.CollectionItemsRequest;
import com.omninest.modules.reader.dto.ReaderDtos.CreateCollectionRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderBatchRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderBatchResponse;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderCollectionDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderFacetsDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderProgressDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReorderCollectionItemsRequest;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateCollectionRequest;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateReadingStatusRequest;
import com.omninest.modules.reader.service.ReaderBatchService;
import com.omninest.modules.reader.service.ReaderCollectionService;
import com.omninest.modules.reader.service.ReaderItemService;
import com.omninest.modules.reader.service.ReaderProgressService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 阅读库组织与管理控制器：显式阅读状态、自定义书单、服务端分面聚合与批量操作。
 */
@Tag(name = "阅读库组织与书单", description = "用户级阅读状态、自定义书单、分面计数与三端批量管理")
@RestController
@RequiredArgsConstructor
public class ReaderOrganizationController {

    private final CurrentUserContext currentUserContext;
    private final ReaderProgressService readerProgressService;
    private final ReaderCollectionService readerCollectionService;
    private final ReaderItemService readerItemService;
    private final ReaderBatchService readerBatchService;

    // ==================== 显式阅读状态 ====================

    @Operation(summary = "显式设置阅读状态", description = "设置当前用户的单书阅读状态（UNREAD / READING / COMPLETED），共享空间各成员互不影响")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/reader/items/{itemId}/status")
    ApiResponse<ReaderProgressDto> updateReadingStatus(
            @PathVariable UUID itemId,
            @Valid @RequestBody UpdateReadingStatusRequest request
    ) {
        return ApiResponse.success(readerProgressService.setReadingStatus(
                currentUserContext.requireCurrentUserId(),
                itemId,
                request.readingStatus(),
                request.resetProgress()
        ));
    }

    // ==================== 服务端分面统计 ====================

    @Operation(summary = "获取书库分面计数", description = "返回当前可见范围内的状态计数与 Top 24 高频标签")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/facets")
    ApiResponse<ReaderFacetsDto> getFacets(
            @RequestParam(required = false) String readerType,
            @RequestParam(defaultValue = "false") boolean bookshelfOnly,
            @RequestParam(required = false) UUID collectionId,
            @RequestParam(required = false) String spaceType
    ) {
        return ApiResponse.success(readerItemService.getFacets(
                currentUserContext.requireCurrentUserId(),
                readerType,
                bookshelfOnly,
                collectionId,
                spaceType
        ));
    }

    // ==================== 自定义书单 ====================

    @Operation(summary = "获取自定义书单列表", description = "返回当前用户的全部自定义书单，含条目计数与封面预览")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/collections")
    ApiResponse<List<ReaderCollectionDto>> listCollections() {
        return ApiResponse.success(readerCollectionService.listCollections(currentUserContext.requireCurrentUserId()));
    }

    @Operation(summary = "创建自定义书单")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PostMapping("/api/v1/reader/collections")
    ApiResponse<ReaderCollectionDto> createCollection(@Valid @RequestBody CreateCollectionRequest request) {
        return ApiResponse.success(readerCollectionService.createCollection(
                currentUserContext.requireCurrentUserId(), request));
    }

    @Operation(summary = "更新自定义书单")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/reader/collections/{collectionId}")
    ApiResponse<ReaderCollectionDto> updateCollection(
            @PathVariable UUID collectionId,
            @Valid @RequestBody UpdateCollectionRequest request
    ) {
        return ApiResponse.success(readerCollectionService.updateCollection(
                currentUserContext.requireCurrentUserId(), collectionId, request));
    }

    @Operation(summary = "删除自定义书单", description = "仅删除书单与归类映射，不删除书籍条目")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @DeleteMapping("/api/v1/reader/collections/{collectionId}")
    ApiResponse<Void> deleteCollection(@PathVariable UUID collectionId) {
        readerCollectionService.deleteCollection(currentUserContext.requireCurrentUserId(), collectionId);
        return ApiResponse.success();
    }

    @Operation(summary = "向书单添加书籍")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PostMapping("/api/v1/reader/collections/{collectionId}/items")
    ApiResponse<Integer> addCollectionItems(
            @PathVariable UUID collectionId,
            @Valid @RequestBody CollectionItemsRequest request
    ) {
        return ApiResponse.success(readerCollectionService.addItems(
                currentUserContext.requireCurrentUserId(), collectionId, request.itemIds()));
    }

    @Operation(summary = "从书单移除书籍")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @DeleteMapping("/api/v1/reader/collections/{collectionId}/items")
    ApiResponse<Void> removeCollectionItems(
            @PathVariable UUID collectionId,
            @Valid @RequestBody CollectionItemsRequest request
    ) {
        readerCollectionService.removeItems(
                currentUserContext.requireCurrentUserId(), collectionId, request.itemIds());
        return ApiResponse.success();
    }

    @Operation(summary = "重排书单内书籍顺序")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/reader/collections/{collectionId}/items/reorder")
    ApiResponse<Void> reorderCollectionItems(
            @PathVariable UUID collectionId,
            @Valid @RequestBody ReorderCollectionItemsRequest request
    ) {
        readerCollectionService.reorderItems(
                currentUserContext.requireCurrentUserId(), collectionId, request.orderedItemIds());
        return ApiResponse.success();
    }

    // ==================== 批量管理 ====================

    @Operation(summary = "批量管理阅读条目", description = "支持批量加入/移出书架、设置阅读状态、归入/移出书单、排队在线刮削与删除")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PostMapping("/api/v1/reader/items/batch")
    ApiResponse<ReaderBatchResponse> batchExecute(@Valid @RequestBody ReaderBatchRequest request) {
        return ApiResponse.success(readerBatchService.execute(currentUserContext.requireCurrentUser(), request));
    }
}
