package com.omninest.modules.file.dto;

import io.swagger.v3.oas.annotations.media.Schema;

/**
 * OAuth 授权开始结果。
 *
 * @author OmniNest
 */
@Schema(description = "OAuth 授权开始结果")
public record OAuthStartResponse(
        @Schema(description = "授权 URL") String authorizationUrl,
        @Schema(description = "state") String state,
        @Schema(description = "一次性浏览器交接启动 URL（供子路径 Web 与原生客户端经系统浏览器种下绑定 Cookie 后 302 到三方授权页）")
        String launchUrl
) {
    /** 兼容仅含 authorizationUrl 与 state 的两参构造器。 */
    public OAuthStartResponse(String authorizationUrl, String state) {
        this(authorizationUrl, state, null);
    }
}
