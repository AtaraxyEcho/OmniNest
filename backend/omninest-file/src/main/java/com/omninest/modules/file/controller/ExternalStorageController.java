package com.omninest.modules.file.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.api.PageClamps;
import com.omninest.common.api.PageResponse;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.BrowserSecurityPolicy;
import com.omninest.common.security.ClientIpResolver;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.file.dto.ConnectorOAuthAppDto;
import com.omninest.modules.file.dto.CreateImportTaskRequest;
import com.omninest.modules.file.dto.ExternalContentTicketDtos.CreateExternalContentTicketRequest;
import com.omninest.modules.file.dto.ExternalContentTicketDtos.ExternalContentTicketDto;
import com.omninest.modules.file.dto.ExternalFileListDto;
import com.omninest.modules.file.dto.ExternalSpaceDto;
import com.omninest.modules.file.dto.ExternalStorageConnectorDto;
import com.omninest.modules.file.dto.ExternalStorageTestResultDto;
import com.omninest.modules.file.dto.ImportTaskDto;
import com.omninest.modules.file.dto.OAuthStartResponse;
import com.omninest.modules.file.dto.SaveConnectorOAuthAppRequest;
import com.omninest.modules.file.service.ExternalContentDirectAccessService;
import com.omninest.modules.file.service.ExternalStorageOAuthService;
import com.omninest.modules.file.service.ExternalStorageService;
import com.omninest.modules.user.config.InitialSetupProperties;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Pattern;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseCookie;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.CookieValue;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 外部存储 API。远程源只读浏览与导入，不提供远端写操作。
 *
 * @author OmniNest
 */
@RestController
@Tag(name = "外部存储", description = "远程来源浏览与导入到受管存储")
@Slf4j
public class ExternalStorageController {
    private static final String OAUTH_BINDING_COOKIE = "omninest_oauth_binding";
    private static final Duration OAUTH_BINDING_TTL = Duration.ofMinutes(10);
    /** 连接器编码是匿名端点上的路径变量，先按白名单字符集收口再进日志与业务。 */
    private static final Pattern PROVIDER_CODE_PATTERN = Pattern.compile("^[A-Za-z0-9_-]{1,32}$");

    private final ExternalStorageService externalStorageService;
    private final ExternalContentDirectAccessService externalContentDirectAccessService;
    private final CurrentUserContext currentUserContext;
    private final ExternalStorageOAuthService oauthService;
    private final RateLimitService rateLimitService;
    private final ClientIpResolver clientIpResolver;
    private final InitialSetupProperties setupProperties;
    private final BrowserSecurityPolicy browserSecurityPolicy;

    @Autowired
    public ExternalStorageController(
            ExternalStorageService externalStorageService,
            ExternalContentDirectAccessService externalContentDirectAccessService,
            CurrentUserContext currentUserContext,
            ExternalStorageOAuthService oauthService,
            RateLimitService rateLimitService,
            ClientIpResolver clientIpResolver,
            InitialSetupProperties setupProperties,
            BrowserSecurityPolicy browserSecurityPolicy
    ) {
        this.externalStorageService = externalStorageService;
        this.externalContentDirectAccessService = externalContentDirectAccessService;
        this.currentUserContext = currentUserContext;
        this.oauthService = oauthService;
        this.rateLimitService = rateLimitService;
        this.clientIpResolver = clientIpResolver;
        this.setupProperties = setupProperties;
        this.browserSecurityPolicy = browserSecurityPolicy;
    }

    /** 兼容旧单测的 7 参构造器。 */
    public ExternalStorageController(
            ExternalStorageService externalStorageService,
            CurrentUserContext currentUserContext,
            ExternalStorageOAuthService oauthService,
            RateLimitService rateLimitService,
            ClientIpResolver clientIpResolver,
            InitialSetupProperties setupProperties,
            BrowserSecurityPolicy browserSecurityPolicy
    ) {
        this(externalStorageService, null, currentUserContext, oauthService,
                rateLimitService, clientIpResolver, setupProperties, browserSecurityPolicy);
    }

    @Operation(summary = "列出连接器目录", description = "返回可接入的远程存储类型")
    @GetMapping("/api/v1/external-connectors")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<List<ExternalStorageConnectorDto>> listConnectors() {
        return ApiResponse.success(externalStorageService.listConnectors());
    }

    @Operation(summary = "开始 OAuth 授权", description = "返回第三方授权 URL")
    @PostMapping("/api/v1/external-connectors/{code}/oauth/start")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_WRITE + "')")
    ApiResponse<OAuthStartResponse> oauthStart(
            @PathVariable String code,
            @RequestParam UUID accountId,
            HttpServletResponse response
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        ExternalStorageOAuthService.StartedAuthorization started =
                oauthService.start(ownerUserId, code, accountId);
        // 绑定随机数只通过 HttpOnly Cookie 交给发起浏览器，绝不进入授权 URL 或响应体。
        response.addHeader(
                HttpHeaders.SET_COOKIE,
                bindingCookie(started.bindingNonce(), OAUTH_BINDING_TTL).toString()
        );
        String launchUrl = null;
        if (started.launchTicket() != null && !started.launchTicket().isBlank()) {
            String normalizedCode = code.trim().toUpperCase(Locale.ROOT);
            launchUrl = "/api/v1/external-connectors/"
                    + URLEncoder.encode(normalizedCode, StandardCharsets.UTF_8)
                    + "/oauth/launch?ticket="
                    + URLEncoder.encode(started.launchTicket(), StandardCharsets.UTF_8);
        }
        return ApiResponse.success(new OAuthStartResponse(started.authorizationUrl(), started.state(), launchUrl));
    }

    /**
     * 一次性浏览器启动交接端点：供原生桌面/移动端唤起外部浏览器或子路径 Web 新标签页访问。
     *
     * <p>通过消费一次性票据为当前承接授权的浏览器种下 {@code omninest_oauth_binding} Cookie，
     * 再 302 跳转至三方授权页，解决 Dart Dio 丢弃 {@code Set-Cookie} 导致外部浏览器回调必败的问题。</p>
     */
    @Operation(summary = "OAuth 浏览器启动交接", description = "消费一次性启动票据并写入绑定 Cookie 后 302 跳转至三方授权页")
    @GetMapping("/api/v1/external-connectors/{providerCode}/oauth/launch")
    ResponseEntity<String> oauthLaunch(
            @PathVariable("providerCode") String providerCode,
            @RequestParam(value = "ticket", required = false) String ticket,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        if (providerCode == null || !PROVIDER_CODE_PATTERN.matcher(providerCode).matches()) {
            return oauthResultPage("error");
        }
        String clientIp = clientIpResolver.resolve(
                request.getRemoteAddr(),
                ClientIpResolver.joinHeaderValues(request.getHeaders("X-Forwarded-For")),
                request.getHeader("X-Real-IP")
        );
        try {
            if (!rateLimitService.tryAcquire(
                    "ip:" + clientIp + ":external-oauth-launch", 20, Duration.ofMinutes(1))) {
                throw new BusinessException(ErrorCode.RATE_LIMITED, "OAuth 启动请求过于频繁，请稍后再试");
            }
            ExternalStorageOAuthService.LaunchRedirect redirect =
                    oauthService.consumeLaunchTicket(providerCode, ticket);
            response.addHeader(
                    HttpHeaders.SET_COOKIE,
                    bindingCookie(redirect.bindingNonce(), OAUTH_BINDING_TTL).toString()
            );
            return ResponseEntity.status(HttpStatus.FOUND)
                    .location(URI.create(redirect.authorizationUrl()))
                    .build();
        } catch (BusinessException exception) {
            log.warn("OAuth 启动交接失败: providerCode={}, errorCode={}",
                    providerCode, exception.errorCode());
            return oauthResultPage("error");
        } catch (RuntimeException exception) {
            log.error("OAuth 启动交接异常: providerCode={}, errorType={}",
                    providerCode, exception.getClass().getSimpleName());
            return oauthResultPage("error");
        }
    }

    /**
     * 三方授权回调。
     *
     * <p>授权码的查询参数名由 OAuth2 协议固定为 {@code code}，与路径上的连接器编码变量同名；
     * 路径变量必须改名绑定，否则回调永远取不到授权码。端点由浏览器匿名回跳命中，靠
     * {@code state} 关联本次授权会话并定位账户，因此不再要求 Bearer 令牌。</p>
     */
    @Operation(summary = "OAuth 回调", description = "处理授权码并绑定 token，浏览器匿名回跳后返回前端")
    @GetMapping("/api/v1/external-connectors/{providerCode}/oauth/callback")
    ResponseEntity<String> oauthCallback(
            @PathVariable("providerCode") String providerCode,
            @RequestParam(value = "state", required = false) String state,
            @RequestParam(value = "code", required = false) String authorizationCode,
            @RequestParam(value = "error", required = false) String error,
            @CookieValue(value = OAUTH_BINDING_COOKIE, required = false) String bindingNonce,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        // 匿名端点：连接器编码先按白名单字符集收口，任意路径串不得进入日志与业务处理。
        if (providerCode == null || !PROVIDER_CODE_PATTERN.matcher(providerCode).matches()) {
            return oauthResultPage("error");
        }
        // 匿名端点：按可信代理边界取客户端地址做限流，避免成为可无限重放的探测入口。
        String clientIp = clientIpResolver.resolve(
                request.getRemoteAddr(),
                ClientIpResolver.joinHeaderValues(request.getHeaders("X-Forwarded-For")),
                request.getHeader("X-Real-IP")
        );
        try {
            if (!rateLimitService.tryAcquire(
                    "ip:" + clientIp + ":external-oauth-callback", 20, Duration.ofMinutes(1))) {
                throw new BusinessException(ErrorCode.RATE_LIMITED, "OAuth 回调请求过于频繁，请稍后再试");
            }
            if (error != null && !error.isBlank()) {
                // 三方拒绝或伪造的顶层跳转可能不带 state：此时不清 Cookie，
                // 否则跨站导航只需命中本端点就能擦掉用户正在进行的绑定。
                return oauthResultPage("error");
            }
            // 只有 state 与绑定 nonce 校验通过（handleCallback 内部完成）后才清除
            // 一次性绑定凭证，避免未验签的请求擦除合法会话。
            oauthService.handleCallback(providerCode, state, authorizationCode, bindingNonce);
            response.addHeader(
                    HttpHeaders.SET_COOKIE,
                    bindingCookie("", Duration.ZERO).toString()
            );
            return oauthResultPage("success");
        } catch (BusinessException exception) {
            // 浏览器顶层标签页拿到 JSON 既无法关闭也无法回跳；过期 state、限流
            // 与三方拒绝都统一回到前端结果页。
            log.warn("OAuth 回调处理失败: providerCode={}, errorCode={}",
                    providerCode, exception.errorCode());
            return oauthResultPage("error");
        } catch (RuntimeException exception) {
            // 令牌交换的网络/TLS 异常不能逃逸成顶层 JSON 500；异常对象可能携带
            // 授权码或令牌，只记录类型，不打印原始异常内容。
            log.error("OAuth 回调处理异常: providerCode={}, errorType={}",
                    providerCode, exception.getClass().getSimpleName());
            return oauthResultPage("error");
        }
    }

    /**
     * 构建 OAuth 授权绑定 Cookie。
     *
     * <p>回调是三方站点发起的一次顶层跨站导航，SameSite 必须为 Lax，Strict 会让 Cookie
     * 在回跳时不被发送；Path 使用 "/" 以兼容反代子路径部署（如 /omninest/api/v1/...），
     * 避免 Nginx 未配置 proxy_cookie_path 时浏览器拒绝附带 Cookie。</p>
     */
    private ResponseCookie bindingCookie(String value, Duration maxAge) {
        return ResponseCookie.from(OAUTH_BINDING_COOKIE, value)
                .httpOnly(true)
                .secure(browserSecurityPolicy.refreshCookieSecure())
                .sameSite("Lax")
                .path("/")
                .maxAge(maxAge)
                .build();
    }

    /**
     * 回调结果页：优先 302 回前端，未配置前端地址时给出无脚本的结果页。
     *
     * <p>回调发生在浏览器顶层标签页，返回 JSON 会把用户留在裸文本页；这里只允许
     * http/https 的配置地址，避免把管理员配置变成开放重定向。</p>
     */
    private ResponseEntity<String> oauthResultPage(String status) {
        String base = setupProperties.getWebBaseUrl();
        if (base != null && !base.isBlank()) {
            String normalized = base.trim().replaceAll("/+$", "");
            try {
                URI baseUri = URI.create(normalized);
                if (("http".equalsIgnoreCase(baseUri.getScheme())
                        || "https".equalsIgnoreCase(baseUri.getScheme()))
                        && baseUri.getHost() != null) {
                    String target = normalized + "/#/files?oauth="
                            + URLEncoder.encode(status, StandardCharsets.UTF_8);
                    return ResponseEntity.status(HttpStatus.FOUND).location(URI.create(target)).build();
                }
            } catch (IllegalArgumentException exception) {
                log.warn("OAuth 回跳地址配置不合法，使用本地结果页: errorType={}",
                        exception.getClass().getSimpleName());
            }
        }
        String message = "success".equals(status)
                ? "授权成功，可以关闭此页面并返回 OmniNest。"
                : "授权已取消或失败，请返回 OmniNest 重试。";
        return ResponseEntity.ok()
                .contentType(MediaType.TEXT_HTML)
                .body("<!doctype html><html lang=\"zh-CN\"><head><meta charset=\"utf-8\">"
                        + "<title>OmniNest</title></head><body><p>" + message + "</p></body></html>");
    }

    @Operation(summary = "测试连接", description = "验证外部存储账户是否可连通")
    @PostMapping("/api/v1/external-storages/{accountId}/test")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<ExternalStorageTestResultDto> testConnection(
            @PathVariable UUID accountId
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        return ApiResponse.success(externalStorageService.testConnection(ownerUserId, accountId));
    }

    @Operation(summary = "浏览外部存储", description = "浏览指定外部存储账户中的文件和目录")
    @GetMapping("/api/v1/external-storages/{accountId}/browse")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<ExternalFileListDto> browse(
            @PathVariable UUID accountId,
            @RequestParam(required = false, defaultValue = "/") String path,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "200") int size
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        int safePage = PageClamps.safePage(page);
        int safeSize = PageClamps.safeSize(size, PageClamps.MAX_SIZE, 200);
        return ApiResponse.success(
                externalStorageService.browse(ownerUserId, accountId, path, safePage, safeSize));
    }

    @Operation(summary = "获取空间使用情况", description = "查询指定外部存储账户的空间使用量和配额")
    @GetMapping("/api/v1/external-storages/{accountId}/space")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<ExternalSpaceDto> getSpaceUsage(@PathVariable UUID accountId) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        return ApiResponse.success(externalStorageService.getSpaceUsage(ownerUserId, accountId));
    }

    @Operation(summary = "获取文件系统信息", description = "获取指定外部存储账户的文件系统元信息")
    @GetMapping("/api/v1/external-storages/{accountId}/info")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<Map<String, Object>> getFsInfo(@PathVariable UUID accountId) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        return ApiResponse.success(externalStorageService.getFsInfo(ownerUserId, accountId));
    }

    @Operation(summary = "创建导入任务", description = "从外部存储导入文件到本地存储")
    @PostMapping("/api/v1/external-storages/{accountId}/import")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_WRITE + "')")
    ApiResponse<ImportTaskDto> createImportTask(
            @PathVariable UUID accountId,
            @Valid @RequestBody CreateImportTaskRequest body
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        return ApiResponse.success(externalStorageService.createImportTask(ownerUserId, accountId, body));
    }

    @Operation(summary = "申请外部文件直览或直下票据", description = "签发短期会话票据以直览外部文档、图片或音视频，不向受管网盘复制文件")
    @PostMapping("/api/v1/external-storages/{accountId}/content-ticket")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<ExternalContentTicketDto> createContentTicket(
            @PathVariable UUID accountId,
            @Valid @RequestBody CreateExternalContentTicketRequest body
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        UUID authSessionId = currentUserContext.currentSessionId();
        return ApiResponse.success(externalContentDirectAccessService.issueTicket(
                ownerUserId, authSessionId, accountId, body));
    }

    @Operation(summary = "列出导入任务", description = "列出当前用户的所有导入任务")
    @GetMapping("/api/v1/external-storages/import-tasks")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_READ + "')")
    ApiResponse<PageResponse<ImportTaskDto>> listImportTasks() {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        List<ImportTaskDto> items = externalStorageService.listImportTasks(ownerUserId);
        // 本端点不分页（任务数量级为几十），size 必须报实际返回条数，
        // 写死 50 会让总数超过 50 时分页元数据自相矛盾。
        return ApiResponse.success(PageResponse.of(items, 0, items.size(), items.size()));
    }

    @Operation(summary = "取消导入任务", description = "取消指定的导入任务")
    @DeleteMapping("/api/v1/external-storages/import-tasks/{taskId}")
    @PreAuthorize("hasAuthority('" + Permissions.FILE_WRITE + "')")
    ApiResponse<Void> cancelImportTask(@PathVariable UUID taskId) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        externalStorageService.cancelImportTask(ownerUserId, taskId);
        return ApiResponse.success();
    }

    @Operation(summary = "列出 OAuth 应用", description = "列出实例级连接器 OAuth 应用配置")
    @GetMapping("/api/v1/admin/external-connectors/oauth-apps")
    @PreAuthorize("hasAuthority('" + Permissions.SYSTEM_CONFIG_READ + "')")
    ApiResponse<List<ConnectorOAuthAppDto>> listOAuthApps() {
        return ApiResponse.success(oauthService.listApps());
    }

    @Operation(summary = "保存 OAuth 应用", description = "创建或更新连接器 OAuth 应用")
    @PostMapping("/api/v1/admin/external-connectors/oauth-apps")
    @PreAuthorize("hasAuthority('" + Permissions.SYSTEM_CONFIG_MANAGE + "')")
    ApiResponse<ConnectorOAuthAppDto> saveOAuthApp(
            @Valid @RequestBody SaveConnectorOAuthAppRequest body
    ) {
        return ApiResponse.success(oauthService.saveApp(currentUserContext.requireCurrentUserId(), body));
    }

    @Operation(summary = "删除 OAuth 应用", description = "删除实例级连接器 OAuth 应用配置")
    @DeleteMapping("/api/v1/admin/external-connectors/oauth-apps/{connectorCode}")
    @PreAuthorize("hasAuthority('" + Permissions.SYSTEM_CONFIG_MANAGE + "')")
    ApiResponse<Void> deleteOAuthApp(@PathVariable String connectorCode) {
        oauthService.deleteApp(currentUserContext.requireCurrentUserId(), connectorCode);
        return ApiResponse.success();
    }
}
