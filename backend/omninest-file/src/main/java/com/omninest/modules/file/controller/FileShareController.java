package com.omninest.modules.file.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.api.PageClamps;
import com.omninest.common.api.PageResponse;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.file.dto.AdminFileShareLinkDto;
import com.omninest.modules.file.dto.CreateShareLinkRequest;
import com.omninest.modules.file.dto.FileShareChildDto;
import com.omninest.modules.file.dto.FileShareLinkDto;
import com.omninest.modules.file.dto.FileSharedItemDto;
import com.omninest.modules.file.dto.ShareTransferRequest;
import com.omninest.modules.file.dto.ShareTransferResult;
import com.omninest.modules.file.dto.UpdateShareLinkRequest;
import com.omninest.modules.file.service.FileShareAccessService;
import com.omninest.modules.file.service.FileShareService;
import com.omninest.modules.file.service.FileShareTransferService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 需要登录身份的文件分享接口。
 *
 * <p>公开令牌访问仍由 FileController 承载；这里集中处理接收关系、分享治理与转存，
 * 避免文件主控制器继续膨胀。</p>
 *
 * @author OmniNest
 */
@RestController
@RequiredArgsConstructor
@Tag(name = "文件分享", description = "定向分享、分享治理与转存")
public class FileShareController {

    private final FileShareService fileShareService;
    private final FileShareAccessService fileShareAccessService;
    private final FileShareTransferService fileShareTransferService;
    private final CurrentUserContext currentUserContext;

    @Operation(summary = "列出共享给我的文件", description = "列出其他用户共享给当前用户的文件")
    @GetMapping("/api/v1/files/shared-with-me")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<PageResponse<FileSharedItemDto>> listSharedWithMe(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "200") int size
    ) {
        size = PageClamps.safeSize(size, PageClamps.MAX_SIZE, 200);
        UUID userId = currentUserContext.requireCurrentUserId();
        var items = fileShareService.listSharedWithMePage(userId, page, size);
        return ApiResponse.success(PageResponse.of(
                items.getContent(), items.getNumber(), items.getSize(), items.getTotalElements()));
    }

    @Operation(summary = "浏览定向分享给我的文件夹", description = "接收人逐级查看被定向分享给自己的文件夹内容")
    @GetMapping("/api/v1/files/shared-with-me/{shareId}/children")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<PageResponse<FileShareChildDto>> sharedWithMeChildren(
            @PathVariable UUID shareId,
            @RequestParam(required = false) UUID parentId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        size = PageClamps.safeSize(size, PageClamps.MAX_SIZE, 50);
        UUID userId = currentUserContext.requireCurrentUserId();
        Page<FileShareChildDto> items = fileShareAccessService.shareChildrenForRecipient(
                userId, shareId, parentId, page, size);
        return ApiResponse.success(PageResponse.of(
                items.getContent(), items.getNumber(), items.getSize(), items.getTotalElements()));
    }

    @Operation(summary = "转存定向分享", description = "将分享给当前用户的个人空间文件或文件夹复制到其个人空间")
    @PostMapping("/api/v1/files/shares/{shareId}/transfer")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_WRITE + "')")
    ApiResponse<ShareTransferResult> transferShare(
            @PathVariable UUID shareId,
            @Valid @RequestBody(required = false) ShareTransferRequest body
    ) {
        return ApiResponse.success(fileShareTransferService.transfer(
                currentUserContext.requireCurrentUserId(), shareId, body));
    }

    @Operation(summary = "列出我的分享链接", description = "列出当前用户创建的所有分享链接")
    @GetMapping("/api/v1/files/shares")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<PageResponse<FileShareLinkDto>> listShareLinks(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "200") int size
    ) {
        size = PageClamps.safeSize(size, PageClamps.MAX_SIZE, 200);
        UUID userId = currentUserContext.requireCurrentUserId();
        var items = fileShareService.listMySharesPage(userId, page, size);
        return ApiResponse.success(PageResponse.of(
                items.getContent(), items.getNumber(), items.getSize(), items.getTotalElements()));
    }

    @Operation(summary = "创建分享链接", description = "为指定文件创建分享链接，可设置密码、过期时间")
    @PostMapping("/api/v1/files/shares")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_WRITE + "')")
    ApiResponse<FileShareLinkDto> createShare(@Valid @RequestBody CreateShareLinkRequest body) {
        return ApiResponse.success(fileShareService.createShare(
                currentUserContext.requireCurrentUserId(), body));
    }

    @Operation(summary = "修改分享链接设置", description = "修改密码、有效期、访问上限与内容策略，令牌保持不变")
    @PatchMapping("/api/v1/files/shares/{shareId}")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_WRITE + "')")
    ApiResponse<FileShareLinkDto> updateShare(
            @PathVariable UUID shareId,
            @Valid @RequestBody UpdateShareLinkRequest body
    ) {
        return ApiResponse.success(fileShareService.updateShare(
                currentUserContext.requireCurrentUserId(), shareId, body));
    }

    @Operation(summary = "撤销分享链接", description = "撤销当前用户创建的指定分享链接")
    @DeleteMapping("/api/v1/files/shares/{shareId}")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_WRITE + "')")
    ApiResponse<Void> revokeShare(@PathVariable UUID shareId) {
        fileShareService.revokeShare(currentUserContext.requireCurrentUserId(), shareId);
        return ApiResponse.success();
    }

    @Operation(summary = "全站分享链接列表", description = "管理员分页查看全部未撤销的分享链接，含所有者身份")
    @GetMapping("/api/v1/admin/files/shares")
    @PreAuthorize("hasAuthority('" + Permissions.SYSTEM_USER_MANAGE + "')")
    ApiResponse<PageResponse<AdminFileShareLinkDto>> listAllShareLinks(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        size = PageClamps.safeSize(size, PageClamps.MAX_SIZE, 50);
        var items = fileShareService.listAllSharesPage(
                currentUserContext.requireCurrentUserId(), page, size);
        return ApiResponse.success(PageResponse.of(
                items.getContent(), items.getNumber(), items.getSize(), items.getTotalElements()));
    }
}
