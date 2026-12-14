package com.omninest.modules.file.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.file.service.PlaybackSessionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 滑动播放会话生命周期接口（心跳续约与主动销毁）。
 *
 * @author OmniNest
 */
@RestController
@RequiredArgsConstructor
@Tag(name = "播放会话", description = "媒体与外部文件滑动播放会话心跳续约与销毁")
public class PlaybackSessionController {

    private final PlaybackSessionService playbackSessionService;
    private final CurrentUserContext currentUserContext;

    @Operation(summary = "播放会话心跳续约", description = "延长滑动播放会话有效期（不超过 12 小时硬上限），播放地址保持不变")
    @PostMapping("/api/v1/playback-sessions/{sessionId}/heartbeat")
    @PreAuthorize("hasAnyAuthority('" + Permissions.FILE_READ + "','" + Permissions.MEDIA_READ + "')")
    ApiResponse<PlaybackSessionService.HeartbeatResult> heartbeat(@PathVariable String sessionId) {
        UUID userId = currentUserContext.requireCurrentUserId();
        UUID authSessionId = currentUserContext.currentSessionId();
        return ApiResponse.success(playbackSessionService.heartbeat(
                userId, authSessionId, sessionId, currentAuthorities()));
    }

    @Operation(summary = "主动销毁播放会话", description = "退出播放器、切集或关闭预览时立即释放播放会话")
    @DeleteMapping("/api/v1/playback-sessions/{sessionId}")
    @PreAuthorize("hasAnyAuthority('" + Permissions.FILE_READ + "','" + Permissions.MEDIA_READ + "')")
    ApiResponse<Void> revoke(@PathVariable String sessionId) {
        UUID userId = currentUserContext.requireCurrentUserId();
        playbackSessionService.revoke(userId, sessionId);
        return ApiResponse.success();
    }

    private Set<String> currentAuthorities() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null || authentication.getAuthorities() == null) {
            return Set.of();
        }
        return authentication.getAuthorities().stream()
                .map(GrantedAuthority::getAuthority)
                .collect(Collectors.toSet());
    }
}
