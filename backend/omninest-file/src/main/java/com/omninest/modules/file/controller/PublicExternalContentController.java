package com.omninest.modules.file.controller;

import com.omninest.modules.file.dto.MediaDeliveryTarget;
import com.omninest.modules.file.service.ExternalContentDirectAccessService;
import com.omninest.modules.file.web.ContentDeliveryResponseWriter;
import io.swagger.v3.oas.annotations.Operation;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestMethod;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 外部存储文件公开直览与直下端点（由短期会话令牌或签发票据鉴权）。
 *
 * @author OmniNest
 */
@RestController
@RequiredArgsConstructor
public class PublicExternalContentController {

    private final ExternalContentDirectAccessService directAccessService;
    private final ContentDeliveryResponseWriter responseWriter;

    @Operation(summary = "外部存储文件直览/直下", description = "校验外部直览会话票据并支持 HTTP Range、302 预签名与 Nginx 加速")
    @RequestMapping(
            value = "/api/v1/public/external-content/{token}",
            method = {RequestMethod.GET, RequestMethod.HEAD}
    )
    ResponseEntity<Object> content(
            @PathVariable String token,
            @RequestParam(defaultValue = "false") boolean download,
            HttpServletRequest request
    ) {
        MediaDeliveryTarget.DeliveryContext context = MediaDeliveryTarget.DeliveryContext.of(
                responseWriter.isHttps(request),
                download
        );
        MediaDeliveryTarget target = directAccessService.resolveDirectDelivery(token, context);
        return responseWriter.write(target, request, download);
    }
}
