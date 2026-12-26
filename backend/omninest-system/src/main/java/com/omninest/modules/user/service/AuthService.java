package com.omninest.modules.user.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.ActiveSessionRegistry;
import com.omninest.common.security.AuthenticationTokenPolicy;
import com.omninest.common.security.Roles;
import com.omninest.common.user.UserAvatarAssetPort;
import com.omninest.modules.quota.service.StorageQuotaService;
import com.omninest.modules.user.domain.AuthActiveSession;
import com.omninest.modules.user.domain.AuthRole;
import com.omninest.modules.user.domain.AuthUser;
import com.omninest.modules.user.dto.AuthTokenResponse;
import com.omninest.modules.user.dto.LoginRequest;
import com.omninest.modules.user.dto.RegisterRequest;
import com.omninest.modules.user.dto.TwoFactorDtos.TwoFactorBootstrapEnableResponse;
import com.omninest.modules.user.dto.TwoFactorDtos.TwoFactorSetupResponse;
import com.omninest.modules.user.dto.AuthUserDto;
import com.omninest.modules.user.util.AuthUserMapper;
import com.omninest.modules.user.security.ClientPlatform;
import com.omninest.modules.user.repository.ActiveSessionRepository;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.user.repository.AuthRoleRepository;
import com.omninest.modules.user.repository.AuthUserRepository;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthService {
    /** 同一会话的并发刷新宽限期：覆盖多标签页同时刷新，避免被误判为令牌重放。 */
    private static final Duration REFRESH_REPLAY_GRACE = Duration.ofSeconds(10);
    private static final String TOKEN_TYPE = "Bearer";
    /** 两步验证挑战令牌类型：已启用待验证。 */
    public static final String TOKEN_USE_TWO_FACTOR = "2fa";
    /** 两步验证挑战令牌类型：强制角色待注册。 */
    public static final String TOKEN_USE_TWO_FACTOR_SETUP = "2fa_setup";
    /** 两步验证挑战令牌类型：注册引导已确认，待换取登录令牌。 */
    public static final String TOKEN_USE_TWO_FACTOR_FINALIZE = "2fa_finalize";
    /** 首次登录改密挑战令牌。 */
    public static final String TOKEN_USE_PASSWORD_CHANGE = "password_change";
    public static final String CHALLENGE_TYPE_VERIFY = "verify";
    public static final String CHALLENGE_TYPE_ENROLL = "enroll";
    public static final String CHALLENGE_TYPE_PASSWORD_CHANGE = "password_change";
    private static final Duration TWO_FACTOR_CHALLENGE_TTL = Duration.ofMinutes(5);
    /** 登录挑战与两步验证引导的失效文案：与刷新令牌失效区分，避免误导用户去重登。 */
    private static final String CHALLENGE_INVALID = "登录凭证已失效，请重新登录";
    /** 不存在的用户也执行一次同强度 BCrypt，消除用户名枚举的响应时间差。 */
    private static final String DUMMY_PASSWORD_HASH =
            "$2a$12$/cjZ3pCwj52WIu8AMPS.CerPeJL5LZfZz/tNsDY/ZXBpkEKbni0oO";

    private final AuthUserRepository authUserRepository;
    private final AuthRoleRepository authRoleRepository;
    private final PasswordEncoder passwordEncoder;
    private final PasswordPolicy passwordPolicy;
    private final JwtEncoder jwtEncoder;
    private final JwtDecoder jwtDecoder;
    private final AuthenticationTokenPolicy authenticationTokenPolicy;
    private final UserAvatarAssetPort userAvatarAssets;
    private final SessionRevocationService sessionRevocationService;
    private final ActiveSessionRegistry activeSessionRegistry;
    private final LoginAuditService loginAuditService;
    private final ActiveSessionRepository activeSessionRepository;
    private final NotificationPublisher notificationService;
    private final TwoFactorService twoFactorService;
    private final TwoFactorPolicyService twoFactorPolicyService;
    private final RateLimitService rateLimitService;
    private final StorageQuotaService storageQuotaService;
    private final TransactionTemplate transactionTemplate;

    /**
     * 注册账号并签发令牌。
     *
     * <p>BCrypt 哈希在事务外完成，事务只覆盖用户行、会话行与登录时间的写入：
     * 持连接空等约 300ms 的密码计算会迅速占满连接池。</p>
     */
    public AuthTokenResponse register(
            RegisterRequest request,
            String clientPlatform,
            String deviceId,
            String deviceName,
            String ipAddress,
            String userAgent
    ) {
        AuthUser prepared = prepareRegistration(request);
        RegistrationOutcome outcome = transactionTemplate.execute(status -> {
            prepared.getRoles().add(defaultUserRole());
            AuthUser saved = authUserRepository.save(prepared);
            // 注册与登录必须共享同一套强制 2FA 策略：否则被纳入强制策略的角色
            // 可以绕过登录入口，用注册接口直接拿到正式令牌。
            if (twoFactorPolicyService.isRequired(saved)) {
                return new RegistrationOutcome(saved, null);
            }
            saved.setLastLoginAt(Instant.now());
            authUserRepository.save(saved);
            return new RegistrationOutcome(saved, registerSession(
                    saved,
                    UUID.randomUUID(),
                    ClientPlatform.normalize(clientPlatform),
                    deviceId,
                    deviceName,
                    ipAddress
            ));
        });
        if (outcome == null || outcome.session() == null) {
            AuthUser pending = outcome == null ? prepared : outcome.profile();
            UUID userId = pending.getId();
            // 账号已写库并分配角色，只是未签发令牌。审计必须留痕，否则管理员在
            // 登录审计里看不到"该账号注册后停在 2FA 引导"这一状态。
            auditLogin(pending, pending.getUsername(), clientPlatform, deviceId, deviceName,
                    ipAddress, userAgent, "CHALLENGE", "注册后待完成两步验证");
            log.info("注册命中强制两步验证，返回注册引导挑战: userId={}", userId);
            return buildChallengeResponse(userId, CHALLENGE_TYPE_ENROLL);
        }
        AuthUser profile = outcome.profile();
        auditLogin(profile, profile.getUsername(), clientPlatform, deviceId, deviceName,
                ipAddress, userAgent, "SUCCESS", null);
        log.info("用户注册成功: userId={}, username={}", profile.getId(), profile.getUsername());
        // 注册事务内的角色集合来自刚写入的关联，事务结束后无法再懒加载权限；
        // 重新按完整图层读取一次用于签发 JWT。
        AuthUser issued = authUserRepository.findWithRolesAndPermissionsById(profile.getId())
                .orElse(profile);
        SessionRegistration registration = outcome.session();
        return issueToken(
                toDto(issued),
                registration.sessionId(),
                registration.expiresAt(),
                registration.refreshJti());
    }

    /**
     * 账号密码登录。
     *
     * <p>密码校验与用户读取在事务外执行；会话与登录时间由 {@link #completeLogin}
     * 内部的事务模板写入，审计与会话互斥各自使用独立事务，避免外层连接上再申请第二个连接。</p>
     */
    public AuthTokenResponse login(LoginRequest request, String clientPlatform,
                                   String deviceId, String deviceName,
                                   String ipAddress, String userAgent) {
        AuthUser profile = authenticatePassword(request, clientPlatform, deviceId, deviceName, ipAddress, userAgent);
        if (profile.isPasswordChangeRequired()) {
            return buildPasswordChangeChallengeResponse(profile.getId());
        }
        if (twoFactorService.isEnabled(profile.getId())) {
            return buildChallengeResponse(profile.getId(), CHALLENGE_TYPE_VERIFY);
        }
        // 判定只认「已确认启用」：注册引导中途落库的 enabled=false 半成品凭据不得让
        // 命中强制策略的用户在二次登录时跳过两步验证。
        if (twoFactorPolicyService.isRequired(profile)) {
            return buildChallengeResponse(profile.getId(), CHALLENGE_TYPE_ENROLL);
        }
        log.info("用户登录成功: userId={}, platform={}, ip={}", profile.getId(), clientPlatform, ipAddress);
        return completeLogin(profile, clientPlatform, deviceId, deviceName, ipAddress, userAgent, false);
    }

    /** 管理员创建账户的首次登录必须先替换临时密码，再进入正常验证流程。 */
    public AuthTokenResponse completeRequiredPasswordChange(
            String challengeToken,
            String newPassword,
            String clientPlatform,
            String deviceId,
            String deviceName,
            String ipAddress,
            String userAgent
    ) {
        Jwt challengeJwt = decodeChallengeToken(challengeToken, TOKEN_USE_PASSWORD_CHANGE);
        UUID userId = parseUserId(challengeJwt.getSubject(), CHALLENGE_INVALID);
        requireUserLoginAttemptBudget(userId, "user:%s:password-change", 5, Duration.ofMinutes(15));
        String jti = challengeJwt.getClaimAsString("jti");
        reserveChallengeToken(jti);
        try {
            AuthUser snapshot = loadActiveUserWithRoles(userId);
            if (!snapshot.isPasswordChangeRequired()) {
                throw new BusinessException(ErrorCode.UNAUTHORIZED, CHALLENGE_INVALID);
            }
            passwordPolicy.validate(snapshot.getUsername(), newPassword);
            // 强制首次/重置改密不得复用管理员下发的原临时密码。
            if (passwordEncoder.matches(newPassword, snapshot.getPasswordHash())) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "新密码不能与当前临时密码相同");
            }
            String passwordHash = passwordEncoder.encode(newPassword);
            transactionTemplate.executeWithoutResult(status -> {
                AuthUser managed = authUserRepository.findById(userId)
                        .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, CHALLENGE_INVALID));
                if (!"ACTIVE".equals(managed.getStatus()) || !managed.isPasswordChangeRequired()) {
                    throw new BusinessException(ErrorCode.UNAUTHORIZED, CHALLENGE_INVALID);
                }
                managed.setPasswordHash(passwordHash);
                managed.setPasswordChangeRequired(false);
                authUserRepository.save(managed);
            });

            AuthUser profile = loadActiveUserWithRoles(userId);
            if (twoFactorService.isEnabled(userId)) {
                return buildChallengeResponse(userId, CHALLENGE_TYPE_VERIFY);
            }
            if (twoFactorPolicyService.isRequired(profile)) {
                return buildChallengeResponse(userId, CHALLENGE_TYPE_ENROLL);
            }
            return completeLogin(profile, clientPlatform, deviceId, deviceName, ipAddress, userAgent, false);
        } catch (RuntimeException exception) {
            releaseChallengeToken(jti);
            throw exception;
        }
    }

    /**
     * 两步验证登录第二步：校验挑战令牌与验证码后完成登录。
     *
     * @param challengeToken 第一步返回的挑战令牌
     * @param code 6 位验证码或备份码
     * @param clientPlatform 客户端平台
     * @param deviceId 设备标识
     * @param deviceName 设备名称
     * @param ipAddress 客户端 IP
     * @param userAgent User-Agent
     * @return 访问与刷新令牌
     */
    public AuthTokenResponse completeTwoFactorLogin(
            String challengeToken,
            String code,
            String clientPlatform,
            String deviceId,
            String deviceName,
            String ipAddress,
            String userAgent
    ) {
        Jwt challengeJwt = decodeChallengeToken(challengeToken, TOKEN_USE_TWO_FACTOR);
        UUID userId = parseUserId(challengeJwt.getSubject(), CHALLENGE_INVALID);
        requireUserLoginAttemptBudget(userId, "user:%s:2fa-login", 5, Duration.ofMinutes(1));
        AuthUser profile = loadActiveUserWithRoles(userId);
        if (profile.isPasswordChangeRequired()) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, CHALLENGE_INVALID);
        }
        String jti = challengeJwt.getClaimAsString("jti");
        // 先占用挑战令牌再校验验证码：已消费的令牌重放会在这里被拒绝，
        // 不会进入 verifyCode 白白核销用户的 TOTP 时间步或一次性备份码。
        reserveChallengeToken(jti);
        try {
            twoFactorService.verifyCode(userId, code);
            log.info("用户两步验证登录成功: userId={}, platform={}, ip={}", userId, clientPlatform, ipAddress);
            return completeLogin(profile, clientPlatform, deviceId, deviceName, ipAddress, userAgent, true);
        } catch (RuntimeException exception) {
            // 验证码输错或建会话失败时归还挑战占位：单次失败不应作废整个登录挑战。
            // 已核销的验证码本身不可恢复，防爆破仍由按用户预算承担。
            releaseChallengeToken(jti);
            if (exception instanceof BusinessException business
                    && ErrorCode.TWO_FACTOR_INVALID_CODE.equals(business.errorCode())) {
                auditLogin(profile, profile.getUsername(), clientPlatform, deviceId, deviceName,
                        ipAddress, userAgent, "FAILED", "两步验证码错误");
            }
            throw exception;
        }
    }

    private void reserveChallengeToken(String jti) {
        if (jti == null || jti.isBlank()) {
            return;
        }
        if (!rateLimitService.tryAcquire(
                "omninest:2fa:challenge:" + jti, 1, TWO_FACTOR_CHALLENGE_TTL)) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "两步验证凭证已使用，请重新发起");
        }
    }

    private void releaseChallengeToken(String jti) {
        if (jti == null || jti.isBlank()) {
            return;
        }
        rateLimitService.release("omninest:2fa:challenge:" + jti);
    }

    /**
     * 强制角色注册引导：使用注册挑战令牌生成 TOTP 秘钥。
     *
     * @param challengeToken 注册挑战令牌
     * @param password 登录密码
     * @return 秘钥与 otpauth URI
     */
    public TwoFactorSetupResponse bootstrapTwoFactorSetup(String challengeToken, String password) {
        Jwt challengeJwt = decodeChallengeToken(challengeToken, TOKEN_USE_TWO_FACTOR_SETUP);
        String jti = challengeJwt.getClaimAsString("jti");
        // 占位后立即归还：既允许 setup → enable 期间重复取秘钥，又能挡住绑定完成后
        // 重放同一挑战令牌再次重置待绑定密钥。
        reserveChallengeToken(jti);
        releaseChallengeToken(jti);
        UUID userId = parseUserId(challengeJwt.getSubject(), CHALLENGE_INVALID);
        if (twoFactorService.isEnabled(userId)) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "两步验证已完成绑定，引导令牌已失效");
        }
        requireUserLoginAttemptBudget(userId, "user:%s:2fa-setup", 3, Duration.ofHours(1));
        return twoFactorService.startSetup(userId, password);
    }

    /**
     * 强制角色注册引导：确认验证码启用两步验证，返回备份码与完成令牌。
     *
     * @param challengeToken 注册挑战令牌
     * @param code 认证器验证码
     * @return 备份码与完成令牌
     */
    @Transactional(rollbackFor = Exception.class)
    public TwoFactorBootstrapEnableResponse bootstrapTwoFactorEnable(String challengeToken, String code) {
        Jwt challengeJwt = decodeChallengeToken(challengeToken, TOKEN_USE_TWO_FACTOR_SETUP);
        UUID userId = parseUserId(challengeJwt.getSubject(), CHALLENGE_INVALID);
        requireUserLoginAttemptBudget(userId, "user:%s:2fa-enable", 5, Duration.ofMinutes(1));
        String jti = challengeJwt.getClaimAsString("jti");
        // 与登录第二步同构：先占位再执行一次性写操作，失败时归还，
        // 并发重放不能同时穿透进入 twoFactorService.enable。
        reserveChallengeToken(jti);
        try {
            List<String> backupCodes = twoFactorService.enable(userId, code);
            Instant now = Instant.now();
            String finalizeToken = encodeChallengeToken(
                    userId, TOKEN_USE_TWO_FACTOR_FINALIZE, now, now.plus(TWO_FACTOR_CHALLENGE_TTL));
            return new TwoFactorBootstrapEnableResponse(backupCodes, finalizeToken);
        } catch (RuntimeException exception) {
            releaseChallengeToken(jti);
            throw exception;
        }
    }

    /**
     * 强制角色注册引导：用户确认保存备份码后换取登录令牌。
     *
     * <p>完成令牌必须先“占位”再登录、失败时归还：一次性核销后再建会话，一旦建会话
     * 失败（Redis 抖动、数据库异常），用户已完成 2FA 绑定却再也无法用同一令牌完成登录，
     * 只能回到登录页重来。占位语义与 {@code completeTwoFactorLogin} 保持一致。</p>
     *
     * @param finalizeToken 完成令牌
     * @param clientPlatform 客户端平台
     * @param deviceId 设备标识
     * @param deviceName 设备名称
     * @param ipAddress 客户端 IP
     * @param userAgent User-Agent
     * @return 访问与刷新令牌
     */
    public AuthTokenResponse completeTwoFactorEnrollment(
            String finalizeToken,
            String clientPlatform,
            String deviceId,
            String deviceName,
            String ipAddress,
            String userAgent
    ) {
        Jwt challengeJwt = decodeChallengeToken(finalizeToken, TOKEN_USE_TWO_FACTOR_FINALIZE);
        UUID userId = parseUserId(challengeJwt.getSubject(), CHALLENGE_INVALID);
        AuthUser profile = loadActiveUserWithRoles(userId);
        if (profile.isPasswordChangeRequired()) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, CHALLENGE_INVALID);
        }
        if (!twoFactorService.isEnabled(userId)) {
            throw new BusinessException(ErrorCode.TWO_FACTOR_NOT_CONFIGURED, "两步验证未配置");
        }
        String jti = challengeJwt.getClaimAsString("jti");
        reserveChallengeToken(jti);
        try {
            log.info("管理员两步验证注册完成: userId={}, platform={}", userId, clientPlatform);
            return completeLogin(profile, clientPlatform, deviceId, deviceName, ipAddress, userAgent, true);
        } catch (RuntimeException exception) {
            releaseChallengeToken(jti);
            throw exception;
        }
    }

    /**
     * 构造两步验证挑战响应，不签发任何业务令牌。
     *
     * @param userId 用户标识
     * @param challengeType verify 或 enroll
     * @return 挑战响应
     */
    public AuthTokenResponse buildChallengeResponse(UUID userId, String challengeType) {
        Instant now = Instant.now();
        Instant expiresAt = now.plus(TWO_FACTOR_CHALLENGE_TTL);
        String tokenUse = CHALLENGE_TYPE_ENROLL.equals(challengeType)
                ? TOKEN_USE_TWO_FACTOR_SETUP
                : TOKEN_USE_TWO_FACTOR;
        String challengeToken = encodeChallengeToken(userId, tokenUse, now, expiresAt);
        return new AuthTokenResponse(
                null,
                null,
                null,
                null,
                null,
                null,
                true,
                challengeToken,
                challengeType,
                formatInstant(expiresAt),
                null
        );
    }

    /** 创建短效首次改密挑战，不签发业务访问令牌或刷新会话。 */
    public AuthTokenResponse buildPasswordChangeChallengeResponse(UUID userId) {
        Instant now = Instant.now();
        Instant expiresAt = now.plus(TWO_FACTOR_CHALLENGE_TTL);
        String challengeToken = encodeChallengeToken(userId, TOKEN_USE_PASSWORD_CHANGE, now, expiresAt);
        return new AuthTokenResponse(
                null,
                null,
                null,
                null,
                null,
                null,
                true,
                challengeToken,
                CHALLENGE_TYPE_PASSWORD_CHANGE,
                formatInstant(expiresAt),
                null
        );
    }

    /**
     * 只读校验两步验证挑战令牌：签名、类型与有效期，不核销 jti。
     *
     * <p>注册引导是 setup → enable 两步向导，同一段令牌需要跨步复用，因此核销被推迟到
     * 流程终态。中间步另各有按用户计的频率预算，且都必须出示令牌之外的秘密（登录密码或
     * 动态验证码），仅持有挑战令牌无法推进流程。</p>
     *
     * @param rawToken 挑战令牌
     * @param expectedUse 期望的 token_use
     * @return 用户标识
     */
    public UUID verifyChallengeToken(String rawToken, String expectedUse) {
        return parseUserId(
                decodeChallengeToken(rawToken, expectedUse).getSubject(), CHALLENGE_INVALID);
    }

    /**
     * 校验并核销两步验证挑战令牌，用于流程终态。
     *
     * @param rawToken 挑战令牌
     * @param expectedUse 期望的 token_use
     * @return 用户标识
     */
    public UUID consumeChallengeToken(String rawToken, String expectedUse) {
        Jwt jwt = decodeChallengeToken(rawToken, expectedUse);
        // 挑战令牌一次性消费：同一 jti 在有效期内第二次出现即拒绝，阻断截获重放
        String jti = jwt.getClaimAsString("jti");
        if (jti != null && !rateLimitService.tryAcquire(
                "omninest:2fa:challenge:" + jti, 1, TWO_FACTOR_CHALLENGE_TTL)) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "两步验证凭证已使用，请重新发起");
        }
        return parseUserId(jwt.getSubject(), CHALLENGE_INVALID);
    }

    private Jwt decodeChallengeToken(String rawToken, String expectedUse) {
        String token = normalizeToken(rawToken);
        Jwt jwt;
        try {
            jwt = jwtDecoder.decode(token);
        } catch (RuntimeException ex) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "两步验证凭证无效");
        }
        if (!expectedUse.equals(jwt.getClaimAsString("token_use"))) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "两步验证凭证无效");
        }
        UUID challengeUserId = parseUserId(jwt.getSubject(), CHALLENGE_INVALID);
        // 管理员重置密码、强制改密或重置 2FA 会推进 access_cutoff_at，此前预签发的挑战令牌必须一并作废。
        if (sessionRevocationService.isTokenStale(challengeUserId, jwt.getIssuedAt())) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, CHALLENGE_INVALID);
        }
        return jwt;
    }

    private void requireUserLoginAttemptBudget(UUID userId, String keyPattern, int limit, Duration window) {
        if (!rateLimitService.tryAcquire(String.format(Locale.ROOT, keyPattern, userId), limit, window)) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "两步验证尝试过于频繁，请稍后再试");
        }
    }

    private AuthUser loadActiveUserWithRoles(UUID userId) {
        AuthUser profile = authUserRepository.findWithRolesAndPermissionsById(userId)
                .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
        if (!"ACTIVE".equals(profile.getStatus())) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "账号已被禁用");
        }
        return profile;
    }

    /**
     * 注册前置准备：查重、校验口令并完成 BCrypt 哈希，全部在事务外执行。
     */
    private AuthUser prepareRegistration(RegisterRequest request) {
        String username = normalizeUsername(request.username());
        if (authUserRepository.existsByUsername(username)) {
            throw new BusinessException(ErrorCode.CONFLICT, "用户名已存在");
        }
        passwordPolicy.validate(username, request.password());
        AuthUser profile = new AuthUser();
        profile.setId(UUID.randomUUID());
        profile.setUsername(username);
        profile.setPasswordHash(passwordEncoder.encode(request.password()));
        profile.setDisplayName(normalizeDisplayName(request.displayName(), username));
        profile.setEmail(normalizeEmail(request.email()));
        // 注册默认配额与管理员创建用户同源读取配置中心，避免实体字段默认值绕过
        // storage.quota.default（0 表示无限制）。
        profile.setQuotaBytes(storageQuotaService.getDefaultQuotaBytes());
        return profile;
    }

    /**
     * 校验账号密码。
     *
     * <p>成功路径必须一次取到角色与权限图：登录不再包在外层事务里，返回后的
     * {@code toDto} 不能再触发懒加载。失败路径只需要用户标识写审计，沿用同一次查询结果。</p>
     */
    private AuthUser authenticatePassword(LoginRequest request, String clientPlatform,
                                          String deviceId, String deviceName,
                                          String ipAddress, String userAgent) {
        String username = normalizeUsername(request.username());
        AuthUser profile = authUserRepository.findByUsernameWithPermissions(username).orElse(null);
        if (profile == null) {
            // 与真实用户的 BCrypt 成本对齐，避免通过响应时间枚举用户名。
            passwordEncoder.matches(request.password(), DUMMY_PASSWORD_HASH);
            auditLogin(null, username, clientPlatform, deviceId, deviceName,
                    ipAddress, userAgent, "FAILED", "用户不存在");
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "用户名或密码错误");
        }
        if (!"ACTIVE".equals(profile.getStatus())) {
            passwordEncoder.matches(request.password(), profile.getPasswordHash());
            auditLogin(profile, username, clientPlatform, deviceId, deviceName,
                    ipAddress, userAgent, "DISABLED", "账号已被禁用");
            // 对外文案与“用户名或密码错误”一致，避免账号存在性与状态被枚举；
            // 真实原因保留在审计日志（DISABLED）
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "用户名或密码错误");
        }
        if (!passwordEncoder.matches(request.password(), profile.getPasswordHash())) {
            auditLogin(profile, username, clientPlatform, deviceId, deviceName,
                    ipAddress, userAgent, "FAILED", "密码错误");
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "用户名或密码错误");
        }
        return profile;
    }

    private AuthTokenResponse completeLogin(AuthUser profile, String clientPlatform,
                                            String deviceId, String deviceName,
                                            String ipAddress, String userAgent,
                                            boolean twoFactorVerified) {
        boolean newDevice = isNewDevice(profile.getId(), clientPlatform, deviceId);
        // 平台标识参与互斥判定与 Redis 会话键拼接，必须在落库和登记前先归一化到固定档位，
        // 否则改写大小写即可绕开同平台互斥，并把任意长字符串写进键空间。
        String platform = ClientPlatform.normalize(clientPlatform);
        UUID sessionId = UUID.randomUUID();
        Instant loginAt = Instant.now();
        LoginOutcome outcome = transactionTemplate.execute(status -> {
            // 先定向更新登录时间以获取用户行锁并清理一级缓存：既串行化同用户并发登录的同平台互斥，
            // 也保证随后重载的用户实体一定反映最新已提交的状态、角色、密码哈希与强制改密标记。
            authUserRepository.updateLastLoginAt(profile.getId(), loginAt);
            AuthUser authoritative = authUserRepository.findWithRolesAndPermissionsById(profile.getId())
                    .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
            verifyAuthoritativeLoginState(profile, authoritative, twoFactorVerified);
            enforceSamePlatformMutexInTransaction(authoritative.getId(), platform, sessionId);
            SessionRegistration registered =
                    registerSession(authoritative, sessionId, platform, deviceId, deviceName, ipAddress);
            authoritative.setLastLoginAt(loginAt);
            return new LoginOutcome(authoritative, toDto(authoritative), registered);
        });
        AuthUser authoritative = outcome.profile();

        // 审计
        auditLogin(authoritative, authoritative.getUsername(), clientPlatform, deviceId, deviceName,
                ipAddress, userAgent, "SUCCESS", null);

        if (newDevice) {
            notifyNewDevice(authoritative, clientPlatform, deviceName, ipAddress);
        }
        return issueToken(
                outcome.userDto(),
                outcome.session().sessionId(),
                outcome.session().expiresAt(),
                outcome.session().refreshJti());
    }

    /**
     * 在建会话事务内复核权威用户状态，阻止并发禁用、降权、重置密码或变更两步验证策略被旧快照绕过。
     */
    private void verifyAuthoritativeLoginState(
            AuthUser snapshot,
            AuthUser authoritative,
            boolean twoFactorVerified
    ) {
        if (!"ACTIVE".equals(authoritative.getStatus())) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "账号已被禁用");
        }
        if (authoritative.isPasswordChangeRequired()) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "账户需重新登录并修改密码");
        }
        if (!Objects.equals(snapshot.getPasswordHash(), authoritative.getPasswordHash())) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "账号凭证已变更，请重新登录");
        }
        if (twoFactorVerified) {
            if (!twoFactorService.isEnabled(authoritative.getId())) {
                throw new BusinessException(ErrorCode.UNAUTHORIZED, CHALLENGE_INVALID);
            }
        } else if (twoFactorService.isEnabled(authoritative.getId())
                || twoFactorPolicyService.isRequired(authoritative)) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "账号安全状态已变更，请重新登录");
        }
    }

    /**
     * 登记新会话：持久化会话行并在事务提交后写入 Redis 注册表。调用方负责事务边界。
     *
     * <p>刷新令牌 jti 在首次 INSERT 时就写入，避免签发阶段再 findById + save 一次。</p>
     */
    private SessionRegistration registerSession(
            AuthUser profile,
            UUID sessionId,
            String platform,
            String deviceId,
            String deviceName,
            String ipAddress
    ) {
        Instant issuedAt = Instant.now();
        Instant expiresAt = issuedAt.plus(authenticationTokenPolicy.refreshTokenTtl());
        String refreshJti = UUID.randomUUID().toString();
        AuthActiveSession session = new AuthActiveSession();
        session.setId(sessionId);
        session.setUserId(profile.getId());
        session.setClientPlatform(LoginAuditService.clamped(platform, LoginAuditService.CLIENT_PLATFORM_MAX));
        session.setDeviceId(LoginAuditService.clamped(deviceId, LoginAuditService.DEVICE_ID_MAX));
        session.setDeviceName(LoginAuditService.clamped(deviceName, LoginAuditService.DEVICE_NAME_MAX));
        session.setIpAddress(LoginAuditService.clamped(ipAddress, LoginAuditService.IP_ADDRESS_MAX));
        session.setIssuedAt(issuedAt);
        session.setExpiresAt(expiresAt);
        session.setCurrentRefreshJti(refreshJti);
        activeSessionRepository.save(session);
        // Redis 注册表写入延后到数据库提交后，防止事务回滚留下脏活跃会话键。
        Duration refreshTtl = authenticationTokenPolicy.refreshTokenTtl();
        UUID userId = profile.getId();
        runAfterCommit(() -> activeSessionRegistry.register(userId, platform, sessionId, refreshTtl));
        return new SessionRegistration(sessionId, expiresAt, refreshJti);
    }

    public AuthTokenResponse refresh(String refreshToken) {
        String token = normalizeToken(refreshToken);
        Jwt jwt;
        try {
            jwt = jwtDecoder.decode(token);
        } catch (RuntimeException ex) {
            log.warn("JWT 解码失败: {}", ex.getMessage());
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "刷新凭证无效");
        }
        if (!"refresh".equals(jwt.getClaimAsString("token_use"))) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "刷新凭证无效");
        }
        UUID userId = parseUserId(jwt.getSubject());
        UUID sessionId = parseSessionId(jwt.getClaimAsString("sid"));
        String presentedJti = jwt.getClaimAsString("jti");

        // 事务仅包裹数据库读/写，避免在活动事务内嵌套 REQUIRES_NEW 占双连接或在提交前写 Redis 注册表。
        RefreshOutcome outcome = transactionTemplate.execute(status -> {
            AuthUser profile = authUserRepository.findWithRolesAndPermissionsById(userId)
                    .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
            if (!"ACTIVE".equals(profile.getStatus())) {
                throw new BusinessException(ErrorCode.UNAUTHORIZED, "账号已被禁用");
            }
            if (profile.isPasswordChangeRequired()) {
                throw new BusinessException(ErrorCode.UNAUTHORIZED, "账户需重新登录并修改密码");
            }

            AuthActiveSession session = activeSessionRepository.findByIdAndUserId(sessionId, userId)
                    .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "活动会话不存在"));
            Instant now = Instant.now();
            if (session.isRevoked()) {
                throw new BusinessException(ErrorCode.UNAUTHORIZED, "活动会话已撤销");
            }
            if (session.getExpiresAt() == null || !session.getExpiresAt().isAfter(now)) {
                throw new BusinessException(ErrorCode.UNAUTHORIZED, "活动会话已过期");
            }
            if (sessionRevocationService.isRevoked(userId, sessionId)) {
                throw new BusinessException(ErrorCode.UNAUTHORIZED, "会话已在其他设备登录");
            }
            // 刷新令牌轮换与重放检测：会话只认最近签发的 jti，旧令牌再次出现即判定令牌泄露，
            // 撤销整个会话迫使全部设备重新登录。存量会话（jti 为空）首次刷新时建立 jti。
            String currentJti = session.getCurrentRefreshJti();
            if (currentJti != null && !currentJti.equals(presentedJti)) {
                if (withinRefreshGrace(session, presentedJti, now)) {
                    // 多标签页并发刷新：后到请求不吊销会话，也不再次轮换，
                    // 直接下发当前 jti 对应的刷新令牌，让两个标签页收敛到同一枚。
                    session.setLastActiveAt(now);
                    slideSessionExpiry(session, now);
                    activeSessionRepository.save(session);
                    return RefreshOutcome.issued(
                            toDto(profile),
                            ClientPlatform.normalize(session.getClientPlatform()),
                            session.getExpiresAt(),
                            currentJti
                    );
                }
                session.setRevokedAt(now);
                session.setRevokeReason("刷新令牌重放，会话已撤销");
                activeSessionRepository.save(session);
                return RefreshOutcome.replayDetected();
            }
            String rotatedJti = UUID.randomUUID().toString();
            session.setPreviousRefreshJti(currentJti);
            session.setRefreshRotatedAt(now);
            session.setCurrentRefreshJti(rotatedJti);
            session.setLastActiveAt(now);
            slideSessionExpiry(session, now);
            activeSessionRepository.save(session);
            return RefreshOutcome.issued(
                    toDto(profile),
                    ClientPlatform.normalize(session.getClientPlatform()),
                    session.getExpiresAt(),
                    rotatedJti
            );
        });
        if (outcome == null || outcome.replayed()) {
            // 在会话撤销状态已提交且释放外层连接后再写吊销记录与 Redis 黑名单。
            sessionRevocationService.revokeSession(
                    userId, sessionId, authenticationTokenPolicy.refreshTokenTtl());
            log.warn("检测到刷新令牌重放，撤销会话: userId={}, sessionId={}", userId, sessionId);
            throw new RefreshTokenReplayException("刷新凭证已失效，请重新登录");
        }
        // 活动会话注册表键在数据库提交后同步续期：避免事务回滚留下脏 TTL，同时防止第 30 天先于会话失效。
        Duration refreshTtl = authenticationTokenPolicy.refreshTokenTtl();
        runAfterCommit(() -> activeSessionRegistry.register(userId, outcome.platform(), sessionId, refreshTtl));
        return issueToken(outcome.user(), sessionId, outcome.expiresAt(), outcome.refreshJti());
    }

    private record RefreshOutcome(
            boolean replayed,
            AuthUserDto user,
            String platform,
            Instant expiresAt,
            String refreshJti
    ) {
        private static RefreshOutcome replayDetected() {
            return new RefreshOutcome(true, null, null, null, null);
        }

        private static RefreshOutcome issued(
                AuthUserDto user,
                String platform,
                Instant expiresAt,
                String refreshJti
        ) {
            return new RefreshOutcome(false, user, platform, expiresAt, refreshJti);
        }
    }

    /**
     * 判断旧刷新令牌是否落在轮换宽限期内。
     */
    private boolean withinRefreshGrace(AuthActiveSession session, String presentedJti, Instant now) {
        return presentedJti != null
                && session.getPreviousRefreshJti() != null
                && session.getPreviousRefreshJti().equals(presentedJti)
                && session.getRefreshRotatedAt() != null
                && !now.isAfter(session.getRefreshRotatedAt().plus(REFRESH_REPLAY_GRACE));
    }

    /**
     * 刷新时滑动续期会话有效期：不活跃窗口取刷新令牌 TTL，同时不得超过
     * 自会话签发起算的绝对寿命上限。有效期只延长不收缩，策略上限被调小
     * 或旧会话已越过上限时保持既有截止时间自然到期，不把在线用户立即踢下线。
     *
     * @param session 待续期的活动会话
     * @param now 当前时间
     */
    private void slideSessionExpiry(AuthActiveSession session, Instant now) {
        Duration maxLifetime = authenticationTokenPolicy.refreshSessionMaxLifetime();
        Instant candidate = now.plus(authenticationTokenPolicy.refreshTokenTtl());
        if (maxLifetime != null && !maxLifetime.isNegative() && !maxLifetime.isZero()) {
            Instant anchor = session.getIssuedAt() != null ? session.getIssuedAt() : session.getCreatedAt();
            if (anchor != null) {
                Instant cap = anchor.plus(maxLifetime);
                if (cap.isBefore(candidate)) {
                    candidate = cap;
                }
            }
        }
        if (candidate.isAfter(session.getExpiresAt())) {
            session.setExpiresAt(candidate);
        }
    }

    /**
     * 退出登录：吊销刷新令牌对应的活动会话。
     *
     * 幂等成功语义：凭证缺失、无法解码、类型不符或会话已不存在时直接返回，
     * 仅记录调试日志，保证客户端任何状态下都能完成本地登出清理。
     *
     * @param refreshToken 客户端持有的刷新令牌，Web 端为 Cookie 值
     * @param authenticatedUserId 当前 Bearer 令牌的用户标识，可为空
     * @param authenticatedSessionId 当前 Bearer 令牌的 sid，可为空
     */
    public void logout(String refreshToken, UUID authenticatedUserId, UUID authenticatedSessionId) {
        UUID userId = null;
        UUID sessionId = null;
        if (refreshToken != null && !refreshToken.isBlank()) {
            try {
                Jwt jwt = jwtDecoder.decode(refreshToken.trim());
                if ("refresh".equals(jwt.getClaimAsString("token_use"))) {
                    userId = parseUserId(jwt.getSubject());
                    sessionId = parseSessionId(jwt.getClaimAsString("sid"));
                } else {
                    log.debug("登出令牌类型非 refresh，按幂等成功处理");
                }
            } catch (RuntimeException ex) {
                log.debug("登出令牌无效，按幂等成功处理: {}", ex.getMessage());
            }
        }
        if (userId == null || sessionId == null) {
            // Cookie 丢失但 Access Token 仍有效：按 sid 吊销当前会话。
            userId = authenticatedUserId;
            sessionId = authenticatedSessionId;
        }
        if (userId == null || sessionId == null) {
            return;
        }
        if (activeSessionRepository.findSessionSnapshot(sessionId, userId).isPresent()) {
            // 撤销本身走独立事务；本方法只做无锁存在性判断，不能持有会话行锁，
            // 否则独立事务里的同会话更新会阻塞到自身事务结束。
            sessionRevocationService.revokeSessionAndDeactivate(
                    userId, sessionId, "用户退出登录", authenticationTokenPolicy.refreshTokenTtl());
        }
        if (authenticatedUserId != null
                && authenticatedSessionId != null
                && (!authenticatedSessionId.equals(sessionId) || !authenticatedUserId.equals(userId))) {
            // 刷新令牌对应会话已被清理时仍须继续吊销当前活跃的 Bearer 会话，避免登出后访问令牌继续可用。
            if (activeSessionRepository.findSessionSnapshot(authenticatedSessionId, authenticatedUserId).isPresent()) {
                sessionRevocationService.revokeSessionAndDeactivate(
                        authenticatedUserId,
                        authenticatedSessionId,
                        "用户退出登录",
                        authenticationTokenPolicy.refreshTokenTtl()
                );
            }
        }
    }

    /**
     * 签发访问与刷新令牌。刷新路径传入会话行实际截止时间，保证 JWT 过期
     * 声明、Web 端 Cookie Max-Age 与服务端会话有效期三者一致。
     *
     * @param user 用户信息
     * @param sessionId 会话标识
     * @param refreshExpiresAt 刷新令牌截止时间
     * @param refreshJti 刷新令牌 jti；null 时不携带（仅无会话上下文的兜底路径）
     * @return 令牌响应
     */
    private AuthTokenResponse issueToken(
            AuthUserDto user,
            UUID sessionId,
            Instant refreshExpiresAt,
            String refreshJti
    ) {
        Instant now = Instant.now();
        Instant accessExpiresAt = now.plus(authenticationTokenPolicy.accessTokenTtl());
        String accessToken = encodeToken(user, sessionId, now, accessExpiresAt, "access", true, null);
        String refreshToken = encodeToken(user, sessionId, now, refreshExpiresAt, "refresh", false, refreshJti);
        return new AuthTokenResponse(
                TOKEN_TYPE,
                accessToken,
                formatInstant(accessExpiresAt),
                refreshToken,
                formatInstant(refreshExpiresAt),
                user
        );
    }

    private String encodeToken(
            AuthUserDto user,
            UUID sessionId,
            Instant issuedAt,
            Instant expiresAt,
            String tokenUse,
            boolean includeAuthorities,
            String jti
    ) {
        JwtClaimsSet.Builder claims = JwtClaimsSet.builder()
                .subject(user.id().toString())
                .issuedAt(issuedAt)
                .expiresAt(expiresAt)
                .claim("token_use", tokenUse)
                .claim("sid", sessionId.toString());
        if (jti != null) {
            claims.id(jti);
        }
        if (includeAuthorities) {
            claims.claim("username", user.username());
            claims.claim("role", user.role());
            claims.claim("roles", user.roles());
            claims.claim("permissions", user.permissions());
        }
        JwsHeader headers = JwsHeader.with(MacAlgorithm.HS256).build();
        return jwtEncoder.encode(JwtEncoderParameters.from(headers, claims.build())).getTokenValue();
    }

    private String encodeChallengeToken(UUID userId, String tokenUse, Instant issuedAt, Instant expiresAt) {
        JwtClaimsSet claims = JwtClaimsSet.builder()
                .subject(userId.toString())
                .issuedAt(issuedAt)
                .expiresAt(expiresAt)
                .claim("token_use", tokenUse)
                .id(UUID.randomUUID().toString())
                .build();
        JwsHeader headers = JwsHeader.with(MacAlgorithm.HS256).build();
        return jwtEncoder.encode(JwtEncoderParameters.from(headers, claims)).getTokenValue();
    }

    /**
     * 在登录事务内执行同平台互斥：撤销同平台其他会话，并在事务提交后发布旧会话撤销黑名单。
     */
    private void enforceSamePlatformMutexInTransaction(UUID userId, String clientPlatform, UUID newSessionId) {
        // 以数据库未撤销会话为准，而不是只信 Redis 注册表里的单条最新 sid：
        // Redis 淘汰/重启后仍可能有同一平台的多条旧会话，只吊销其中一条会让其余
        // access token 在 TTL 内继续可用。
        List<AuthActiveSession> existingSessions = activeSessionRepository
                .findByUserIdAndClientPlatformAndRevokedAtIsNull(userId, clientPlatform)
                .stream()
                .filter(session -> !newSessionId.equals(session.getId()))
                .toList();
        if (existingSessions.isEmpty()) {
            return;
        }
        List<UUID> staleSessionIds = existingSessions.stream()
                .map(AuthActiveSession::getId)
                .toList();
        sessionRevocationService.recordRevocations(userId, staleSessionIds);
        activeSessionRepository.revokeByUserAndPlatformExcluding(
                userId, clientPlatform, newSessionId, "同平台新设备登录");
        Duration refreshTtl = authenticationTokenPolicy.refreshTokenTtl();
        runAfterCommit(() -> sessionRevocationService.publishRevocations(userId, staleSessionIds, refreshTtl));
        log.info("同平台互斥: userId={}, platform={}, 已撤销会话数={}",
                userId, clientPlatform, staleSessionIds.size());
    }

    /**
     * 在存在活动事务同步时延后至提交后执行外部副作用；无活动事务时直接执行以兼容单测。
     */
    private void runAfterCommit(Runnable action) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            action.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                action.run();
            }
        });
    }

    /**
     * 判断是否为新设备登录。
     *
     * <p>平台标识必须与落库口径一致地归一化，否则大小写变化会让查询永远不命中；
     * 历史判定覆盖已撤销会话，否则同平台互斥或正常退出后每次登录都会误报新设备。</p>
     */
    private boolean isNewDevice(UUID userId, String clientPlatform, String deviceId) {
        if (deviceId == null || deviceId.isBlank()) {
            return false;
        }
        String platform = ClientPlatform.normalize(clientPlatform);
        String normalizedDeviceId = LoginAuditService.clamped(deviceId, LoginAuditService.DEVICE_ID_MAX);
        return !activeSessionRepository.existsByUserIdAndClientPlatformAndDeviceId(
                userId, platform, normalizedDeviceId);
    }

    private void notifyNewDevice(
            AuthUser profile,
            String clientPlatform,
            String deviceName,
            String ipAddress
    ) {
        try {
            String platform = ClientPlatform.normalize(clientPlatform);
            String deviceInfo = deviceName != null && !deviceName.isBlank()
                    ? deviceName : platform;
            notificationService.create(
                    profile.getId(),
                    "NEW_DEVICE_LOGIN",
                    "新设备登录",
                    "检测到新设备登录: " + deviceInfo + " (" + ipAddress + ")",
                    Map.of("platform", platform, "ip", ipAddress)
            );
        } catch (RuntimeException exception) {
            log.warn("发送新设备登录通知失败: userId={}", profile.getId(), exception);
        }
    }

    /**
     * 记录登录审计日志（独立事务，不随主事务回滚）。
     */
    private void auditLogin(AuthUser user, String username, String clientPlatform,
                            String deviceId, String deviceName,
                            String ipAddress, String userAgent,
                            String result, String failureReason) {
        // 审计落库失败不得改变认证结果或把未知用户名暴露成 409/500。
        try {
            loginAuditService.record(user, username, clientPlatform, deviceId, deviceName,
                    ipAddress, userAgent, result, failureReason);
        } catch (RuntimeException exception) {
            log.warn("登录审计写入失败，不影响认证结果: username={}, result={}, errorType={}",
                    username, result, exception.getClass().getSimpleName());
        }
    }

    private String normalizeUsername(String rawUsername) {
        // 用户名统一按小写存储与查询：数据库唯一索引建在 lower(username) 上，
        // 登录限流键也按小写归一，三者必须同一口径。
        String username = rawUsername == null ? "" : rawUsername.trim().toLowerCase(Locale.ROOT);
        if (username.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "用户名不能为空");
        }
        return username;
    }

    private String normalizeDisplayName(String rawDisplayName, String username) {
        String displayName = rawDisplayName == null ? "" : rawDisplayName.trim();
        return displayName.isEmpty() ? username : displayName;
    }

    private String normalizeEmail(String rawEmail) {
        String email = rawEmail == null ? "" : rawEmail.trim();
        return email.isEmpty() ? null : email;
    }

    private String normalizeToken(String rawToken) {
        String token = rawToken == null ? "" : rawToken.trim();
        if (token.isEmpty()) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "刷新凭证不能为空");
        }
        return token;
    }

    private UUID parseUserId(String subject) {
        return parseUserId(subject, "刷新凭证无效");
    }

    /**
     * 解析令牌主体为用户标识。
     *
     * <p>失效文案由调用方给出：登录挑战、两步验证引导与刷新令牌是三条不同链路，
     * 共用一条"刷新凭证无效"会让用户在 2FA 步骤收到无从判断下一步的提示。</p>
     */
    private UUID parseUserId(String subject, String invalidMessage) {
        try {
            return UUID.fromString(subject);
        } catch (RuntimeException ex) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, invalidMessage);
        }
    }

    private UUID parseSessionId(String sid) {
        if (sid == null || sid.isBlank()) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "刷新凭证缺少会话标识");
        }
        try {
            return UUID.fromString(sid);
        } catch (RuntimeException exception) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "刷新凭证会话标识无效");
        }
    }

    private String formatInstant(Instant instant) {
        return instant.truncatedTo(ChronoUnit.SECONDS).toString();
    }

    private AuthRole defaultUserRole() {
        return authRoleRepository.findByCode(Roles.MEMBER)
                .orElseThrow(() -> new BusinessException(ErrorCode.INTERNAL_ERROR, "默认用户角色未初始化"));
    }

    private AuthUserDto toDto(AuthUser profile) {
        String avatarUrl = AuthUserMapper.resolveAvatarUrl(profile, userAvatarAssets);
        return AuthUserMapper.toDto(profile, avatarUrl);
    }

    /**
     * 登录事务结果：携带事务内重载的权威用户与 DTO，避免游离快照污染令牌权限。
     */
    private record LoginOutcome(AuthUser profile, AuthUserDto userDto, SessionRegistration session) {
    }

    /**
     * 注册写库结果：命中强制 2FA 时没有会话。
     *
     * @param profile 已写入的用户
     * @param session 新会话签发信息，未签发时为 null
     */
    private record RegistrationOutcome(AuthUser profile, SessionRegistration session) {
    }

    /**
     * 新会话签发所需的不可变信息；refreshJti 在首次 INSERT 时已落库。
     *
     * @param sessionId 会话标识
     * @param expiresAt 会话截止时间
     * @param refreshJti 当前刷新令牌 jti
     */
    private record SessionRegistration(UUID sessionId, Instant expiresAt, String refreshJti) {
    }
}
