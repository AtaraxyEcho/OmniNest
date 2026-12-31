package com.omninest.modules.reader.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.CreateOpdsTokenRequest;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.CreateOpdsTokenResponse;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderOpdsOverviewDto;
import com.omninest.modules.reader.service.ReaderOpdsTokenService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * OPDS 独立应用令牌管理控制器（需常规登录态 + {@code media:read} 权限）。
 *
 * @author OmniNest
 */
@Tag(name = "阅读器 OPDS 令牌管理", description = "生成、查看和吊销外部阅读器专用 OPDS 应用令牌")
@RestController
@RequestMapping("/api/v1/reader/opds-tokens")
@RequiredArgsConstructor
public class ReaderOpdsTokenController {

    private final CurrentUserContext currentUserContext;
    private final ReaderOpdsTokenService tokenService;

    @Operation(summary = "查询当前用户的 OPDS 状态与有效令牌列表")
    @GetMapping
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    public ApiResponse<ReaderOpdsOverviewDto> overview() {
        UUID userId = currentUserContext.requireCurrentUser().userId();
        return ApiResponse.success(tokenService.getOverview(userId));
    }

    @Operation(summary = "生成新的 OPDS 应用令牌（明文仅返回一次）")
    @PostMapping
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    public ApiResponse<CreateOpdsTokenResponse> createToken(@Valid @RequestBody CreateOpdsTokenRequest request) {
        UUID userId = currentUserContext.requireCurrentUser().userId();
        return ApiResponse.success(tokenService.createToken(userId, request));
    }

    @Operation(summary = "吊销指定的 OPDS 应用令牌")
    @DeleteMapping("/{tokenId}")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    public ApiResponse<Void> revokeToken(@PathVariable UUID tokenId) {
        UUID userId = currentUserContext.requireCurrentUser().userId();
        tokenService.revokeToken(userId, tokenId);
        return ApiResponse.success();
    }
}
