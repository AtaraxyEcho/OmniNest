package com.omninest.modules.file.controller;

import com.omninest.modules.file.dto.MediaDeliveryTarget;
import com.omninest.modules.file.service.FileContentAccessService;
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
 * 通过文件级短期令牌提供本地与远程引用文件 Range 内容。
 *
 * @author OmniNest
 */
@RestController
@RequiredArgsConstructor
public class PublicFileContentController {

    private final FileContentAccessService fileContentAccessService;
    private final ContentDeliveryResponseWriter responseWriter;

    @Operation(summary = "读取文件内容", description = "校验文件级短期令牌并支持 HTTP Range / 302 / X-Accel-Redirect")
    @RequestMapping(
            value = "/api/v1/public/file-content/{token}",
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
        MediaDeliveryTarget target = fileContentAccessService.resolvePublicTokenDelivery(token, context);
        return responseWriter.write(target, request, download);
    }
}
