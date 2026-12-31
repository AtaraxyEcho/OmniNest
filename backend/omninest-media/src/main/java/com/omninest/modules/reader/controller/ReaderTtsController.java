package com.omninest.modules.reader.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.audit.AdminAuditRecorder;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.CurrentUser;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.FreshAdminActorVerifier;
import com.omninest.common.security.Permissions;
import com.omninest.common.security.Roles;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsConfigStatusDto;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsSynthesizeRequest;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsTestRequest;
import com.omninest.modules.reader.service.ReaderTtsSynthesisService;
import com.omninest.modules.reader.service.ReaderTtsSynthesisService.SynthesizedAudio;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 阅读器神经语音（OpenAI 兼容 TTS）代理控制器。
 *
 * @author OmniNest
 */
@Tag(name = "阅读器神经语音代理", description = "查询神经语音启用状态、代理单句语音合成及管理员试听测试")
@RestController
@RequestMapping("/api/v1/reader/tts")
@RequiredArgsConstructor
public class ReaderTtsController {

    private final ReaderTtsSynthesisService synthesisService;
    private final CurrentUserContext currentUserContext;
    private final FreshAdminActorVerifier adminActorGuard;
    private final RateLimitService rateLimitService;
    private final AdminAuditRecorder adminAuditRecorder;

    @Operation(summary = "查询当前阅读器神经语音能力状态（不含敏感凭据）")
    @GetMapping("/config")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    public ApiResponse<ReaderTtsConfigStatusDto> configStatus() {
        return ApiResponse.success(synthesisService.getClientStatus());
    }

    @Operation(summary = "代理合成单句朗读音频（MP3）")
    @PostMapping("/synthesize")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    public ResponseEntity<byte[]> synthesize(@Valid @RequestBody ReaderTtsSynthesizeRequest request) {
        UUID userId = currentUserContext.requireCurrentUserId();
        if (!rateLimitService.tryAcquire("reader:tts:synthesize:" + userId, 90, Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "语音合成请求过于频繁，请稍后再试");
        }
        SynthesizedAudio audio = synthesisService.synthesize(request);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(audio.contentType()))
                .cacheControl(CacheControl.noStore())
                .body(audio.bytes());
    }

    @Operation(summary = "超级管理员试听测试神经语音连通性与音色")
    @PostMapping("/test")
    @PreAuthorize("hasRole('" + Roles.SUPER_ADMIN + "') and hasAuthority('" + Permissions.SYSTEM_CONFIG_MANAGE + "')")
    public ResponseEntity<byte[]> testSynthesize(@Valid @RequestBody(required = false) ReaderTtsTestRequest request) {
        CurrentUser actor = currentUserContext.requireCurrentUser();
        if (actor.roles() == null || !actor.roles().contains(Roles.SUPER_ADMIN)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "仅超级管理员可测试神经语音外部端点");
        }
        adminActorGuard.requireFreshAdminActor(actor.userId(), Permissions.SYSTEM_CONFIG_MANAGE);
        if (!rateLimitService.tryAcquire("admin:reader-tts-test:" + actor.userId(), 6, Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "试听测试过于频繁，请稍后再试");
        }
        String auditedProvider = synthesisService.resolveAuditedProvider(request);
        String auditedHost = synthesisService.resolveAuditedHost(request);
        String auditedModel = request != null && request.model() != null ? request.model().trim() : "";
        String auditedVoice = request != null && request.voice() != null ? request.voice().trim() : "";
        boolean succeeded = false;
        try {
            SynthesizedAudio audio = synthesisService.synthesizeTest(request);
            succeeded = true;
            return ResponseEntity.ok()
                    .contentType(MediaType.parseMediaType(audio.contentType()))
                    .cacheControl(CacheControl.noStore())
                    .body(audio.bytes());
        } finally {
            adminAuditRecorder.recordWithMetadata(
                    actor.userId(),
                    "ADMIN_READER_TTS_TEST",
                    "reader_tts",
                    null,
                    Map.of(
                            "provider", auditedProvider,
                            "host", auditedHost,
                            "model", auditedModel,
                            "voice", auditedVoice,
                            "outcome", succeeded ? "SUCCESS" : "FAILURE"
                    )
            );
        }
    }
}
