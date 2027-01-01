package com.omninest.modules.reader.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateGroupDto;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateMergeRequest;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateMergeResultDto;
import com.omninest.modules.reader.service.ReaderDuplicateService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 阅读书库语义查重与合并治理控制器。
 *
 * @author OmniNest
 */
@Tag(name = "阅读器重复书治理", description = "扫描跨格式/跨版本语义重复书并安全合并批注与书签")
@RestController
@RequestMapping("/api/v1/reader/admin/duplicates")
@RequiredArgsConstructor
public class ReaderDuplicateController {

    private final CurrentUserContext currentUserContext;
    private final ReaderDuplicateService duplicateService;

    @Operation(summary = "扫描跨格式与语义疑似重复书组")
    @GetMapping
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    public ApiResponse<List<ReaderDuplicateGroupDto>> scanDuplicates() {
        UUID userId = currentUserContext.requireCurrentUser().userId();
        return ApiResponse.success(duplicateService.scanDuplicates(userId));
    }

    @Operation(summary = "合并重复书目并可选迁移批注/书签/书单")
    @PostMapping("/merge")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    public ApiResponse<ReaderDuplicateMergeResultDto> mergeDuplicates(
            @RequestBody @Valid ReaderDuplicateMergeRequest request
    ) {
        UUID userId = currentUserContext.requireCurrentUser().userId();
        return ApiResponse.success(duplicateService.mergeDuplicates(userId, request));
    }
}
