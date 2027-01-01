package com.omninest.modules.user.service;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.MalwareScanGateway;
import com.omninest.common.security.MalwareScanGateway.ScanResult;
import com.omninest.common.security.MalwareScanGateway.Status;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncEventCommand;
import com.omninest.common.sync.SyncScope;
import com.omninest.common.sync.UserSyncEventRecorder;
import com.omninest.common.user.UserAvatarAssetPort;
import com.omninest.modules.quota.port.UserProfileCacheEvictor;
import com.omninest.modules.user.domain.AuthActiveSession;
import com.omninest.modules.user.domain.UserStatus;
import com.omninest.modules.user.dto.AuthUserDto;
import com.omninest.modules.user.domain.AuthUser;
import com.omninest.modules.user.util.AuthUserMapper;
import com.omninest.modules.user.repository.ActiveSessionRepository;
import com.omninest.modules.user.repository.AuthUserRepository;
import com.omninest.modules.notification.port.NotificationPublisher;
import jakarta.annotation.PostConstruct;
import java.io.IOException;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;
import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import java.util.Iterator;

@Slf4j
@Service
@RequiredArgsConstructor
public class CurrentUserService implements UserProfileCacheEvictor {
    private final AuthUserRepository authUserRepository;
    private final ActiveSessionRepository activeSessionRepository;
    private final CurrentUserContext currentUserContext;
    private final PasswordEncoder passwordEncoder;
    private final PasswordPolicy passwordPolicy;
    private final UserAvatarAssetPort userAvatarAssets;
    private final NotificationPublisher notificationService;
    private final SessionRevocationService sessionRevocationService;
    private final UserSessionRevocationService userSessionRevocationService;
    private final ReadThroughCache readThroughCache;
    private final MalwareScanGateway malwareScanGateway;
    private final UserSyncEventRecorder syncEventRecorder;
    private final RateLimitService rateLimitService;
    private final PlatformTransactionManager transactionManager;
    private TransactionTemplate transactionTemplate;

    @PostConstruct
    void initTransactionTemplate() {
        this.transactionTemplate = new TransactionTemplate(transactionManager);
    }

    private static final long MAX_AVATAR_SIZE = 5L * 1024 * 1024;
    private static final Duration AVATAR_URL_TTL = Duration.ofHours(24);
    private static final String PROFILE_CACHE_PREFIX = "omninest:user:profile:";

    /**
     * 读取当前用户资料。
     *
     * <p>不能包读写事务：命中 Redis 时事务在缓存判断之前就已开启，每次 /me 都会
     * 白白借走一个 Hikari 连接。回源查询由仓储自身的只读事务承担。</p>
     */
    public AuthUserDto currentUser() {
        UUID userId = currentUserId();
        String cacheKey = PROFILE_CACHE_PREFIX + userId;
        return readThroughCache.getOrLoad(cacheKey, Duration.ofMinutes(5),
                () -> {
                    AuthUser profile = authUserRepository.findWithRolesAndPermissionsById(userId)
                            .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
                    return toDto(profile);
                },
                AuthUserDto.class);
    }

    /**
     * 驱逐用户资料缓存。
     *
     * <p>资料缓存含角色、权限与配额，TTL 五分钟内不会自愈。管理端改动这些字段时必须主动清除，
     * 否则被改动用户在缓存剩余有效期内读到的仍是旧资料。接口鉴权走 JWT claims，不受此缓存影响。</p>
     *
     * @param userId 用户标识
     */
    @Override
    public void evictProfileCache(UUID userId) {
        if (userId == null) {
            return;
        }
        readThroughCache.invalidate(PROFILE_CACHE_PREFIX + userId);
    }

    @Override
    public void evictProfileCacheAfterCommit(UUID userId) {
        if (userId == null) {
            return;
        }
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            evictProfileCache(userId);
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                evictProfileCache(userId);
            }
        });
    }

    public UUID currentUserId() {
        return currentUserContext.requireCurrentUserId();
    }

    /**
     * 查询用户当前未撤销的活跃会话。
     *
     * @param userId 用户标识
     * @return 活跃会话列表
     */
    @Transactional(readOnly = true)
    public List<AuthActiveSession> activeSessions(UUID userId) {
        return activeSessionRepository.findByUserIdAndRevokedAtIsNullOrderByCreatedAtDesc(userId);
    }

    /**
     * 修改当前用户密码。
     *
     * @param userId 用户 ID
     * @param oldPassword 原密码
     * @param newPassword 新密码
     */
    public void changePassword(UUID userId, String oldPassword, String newPassword) {
        // 改密会校验原密码，必须和登录一样有限流：否则拿到已登录会话即可高频爆破原密码。
        if (!rateLimitService.tryAcquire(
                "user:" + userId + ":password-change", 5, Duration.ofMinutes(15))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "密码修改尝试过于频繁，请稍后再试");
        }
        AuthUser snapshot = authUserRepository.findById(userId)
                .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
        if (!UserStatus.ACTIVE.getValue().equals(snapshot.getStatus())) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不可用");
        }
        // BCrypt（Strength 12）单次 250-350ms：校验与哈希都放在事务外，
        // 否则一次改密会独占数据库连接 600ms 以上。
        if (!passwordEncoder.matches(oldPassword, snapshot.getPasswordHash())) {
            throw new BusinessException(ErrorCode.OLD_PASSWORD_INVALID, "原密码错误");
        }
        passwordPolicy.validate(snapshot.getUsername(), newPassword);
        String newPasswordHash = passwordEncoder.encode(newPassword);

        UUID currentSessionId = currentUserContext.currentSessionId();
        String expectedPasswordHash = snapshot.getPasswordHash();
        transactionTemplate.executeWithoutResult(status -> {
            AuthUser managed = authUserRepository.findById(userId)
                    .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
            // BCrypt 计算在事务外耗时数百毫秒，提交前必须重验账户状态与原密码哈希，
            // 防止并发停用或管理员重置密码后的 TOCTOU 覆盖。
            if (!UserStatus.ACTIVE.getValue().equals(managed.getStatus())) {
                throw new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不可用");
            }
            if (!Objects.equals(expectedPasswordHash, managed.getPasswordHash())) {
                throw new BusinessException(ErrorCode.CONFLICT, "账户密码已发生变更，请重新操作");
            }
            managed.setPasswordHash(newPasswordHash);
            authUserRepository.save(managed);
            // 提交后再淘汰：提交前淘汰会被并发的 /me 读到旧行并重新回填缓存。
            evictProfileCacheAfterCommit(userId);

            // 改密后撤销除当前会话外的全部活跃会话，阻断被盗 refresh 会话继续存活
            userSessionRevocationService.revokeAllExcept(userId, currentSessionId, "PASSWORD_CHANGED");

            // 发送密码修改通知
            notificationService.notifyOrLog(userId, "PASSWORD_CHANGED",
                    "密码已修改", "您的账户密码已成功修改",
                    Map.of("timestamp", Instant.now().toString()));
        });
    }

    /**
     * 上传当前用户头像。
     *
     * <p>校验、ClamAV 扫描与 MinIO 上传都在事务外执行：它们串起来可达数秒，放在
     * {@code @Transactional} 里会让 API 的数据库连接整段被占住。落库与同步事件放在
     * 一个短事务内，同步事件记录器要求外层事务（MANDATORY 传播）。</p>
     *
     * @param userId 用户 ID
     * @param file 图片文件（jpg/png/webp，≤5MB）
     * @return presigned 下载 URL
     */
    public String uploadAvatar(UUID userId, MultipartFile file) {
        if (file == null || file.isEmpty() || file.getSize() <= 0 || file.getSize() > MAX_AVATAR_SIZE) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "头像文件大小不能超过 5MB");
        }
        String contentType = requireSafeAvatar(file);

        // 先确认用户存在再写入新头像对象；旧头像 ID 必须在落库短事务内原子捕获，
        // 避免并发换头像按陈旧快照重复释放同一旧节点而泄漏中间产生的孤儿资产。
        authUserRepository.findById(userId)
                .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
        UUID avatarFileId;
        try {
            avatarFileId = userAvatarAssets.store(
                    userId,
                    "avatar-" + UUID.randomUUID() + extensionOf(file.getOriginalFilename()),
                    contentType,
                    file.getInputStream()
            );
        } catch (IOException exception) {
            log.warn("读取头像上传内容失败: userId={}, errorType={}",
                    userId, exception.getClass().getSimpleName());
            throw new BusinessException(ErrorCode.BAD_REQUEST, "头像上传失败");
        }

        UUID oldAvatarFileId;
        try {
            oldAvatarFileId = transactionTemplate.execute(status -> {
                AuthUser managed = authUserRepository.findById(userId)
                        .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
                UUID previousAvatarId = managed.getAvatarFileId();
                managed.setAvatarFileId(avatarFileId);
                authUserRepository.save(managed);
                // 同一用户其他设备的会话资料（头像/显示名）经偏好作用域事件即时重拉。
                syncEventRecorder.record(new SyncEventCommand(
                        userId,
                        SyncScope.PREFERENCES,
                        "USER_PROFILE",
                        "USER_PROFILE",
                        SyncAction.UPDATED,
                        null,
                        Map.of()
                ));
                return previousAvatarId;
            });
        } catch (RuntimeException exception) {
            // 落库失败时新对象没有任何引用，必须回收，否则每次失败上传都留一个孤儿头像。
            userAvatarAssets.release(userId, avatarFileId);
            throw exception;
        }
        evictProfileCacheAfterCommit(userId);
        if (oldAvatarFileId != null && !oldAvatarFileId.equals(avatarFileId)) {
            releaseAvatarAfterCommit(userId, oldAvatarFileId);
        }

        log.info("头像已上传: userId={}, assetType=AVATAR", userId);

        return userAvatarAssets.downloadUrls(userId, List.of(avatarFileId), AVATAR_URL_TTL)
                .get(avatarFileId);
    }

    private void releaseAvatarAfterCommit(UUID userId, UUID avatarFileId) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            userAvatarAssets.release(userId, avatarFileId);
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                userAvatarAssets.release(userId, avatarFileId);
            }
        });
    }

    /**
     * 移除当前用户头像，并通过资料同步事件通知其它设备刷新。
     *
     * <p>对象释放放在短事务提交之后，避免数据库回滚时资料仍指向已删除对象。</p>
     */
    public void removeAvatar(UUID userId) {
        UUID[] releasedFileId = new UUID[1];
        transactionTemplate.executeWithoutResult(status -> {
            AuthUser managed = authUserRepository.findById(userId)
                    .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
            releasedFileId[0] = managed.getAvatarFileId();
            if (releasedFileId[0] == null) {
                return;
            }
            managed.setAvatarFileId(null);
            authUserRepository.save(managed);
            syncEventRecorder.record(new SyncEventCommand(
                    userId,
                    SyncScope.PREFERENCES,
                    "USER_PROFILE",
                    "USER_PROFILE",
                    SyncAction.UPDATED,
                    null,
                    Map.of()
            ));
        });
        if (releasedFileId[0] != null) {
            evictProfileCache(userId);
            userAvatarAssets.release(userId, releasedFileId[0]);
            log.info("头像已移除: userId={}, assetType=AVATAR", userId);
        }
    }

    /**
     * 旧头像不再被任何资料引用，提交新头像后删除其对象，避免每次换头像留下孤儿。
     */
    /**
     * 保留原扩展名只为让文件名可读；派生路径与对象键由文件模块决定。
     */
    private static String extensionOf(String fileName) {
        if (fileName == null) {
            return "";
        }
        int dot = fileName.lastIndexOf('.');
        if (dot <= 0 || dot == fileName.length() - 1) {
            return "";
        }
        String extension = fileName.substring(dot);
        return extension.length() <= 6 ? extension : "";
    }

    private String requireSafeAvatar(MultipartFile file) {
        String detectedType = inspectAvatar(file);
        try (var inputStream = file.getInputStream()) {
            ScanResult result = malwareScanGateway.scan(inputStream, file.getSize());
            if (result.status() == Status.CLEAN || result.status() == Status.SKIPPED) {
                return detectedType;
            }
            if (result.status() == Status.INFECTED) {
                throw new BusinessException(ErrorCode.FILE_SECURITY_REJECTED, "头像安全扫描未通过");
            }
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "ClamAV 安全扫描不可用");
        } catch (IOException exception) {
            log.warn("读取待扫描头像失败: errorType={}", exception.getClass().getSimpleName());
            throw new BusinessException(ErrorCode.BAD_REQUEST, "无法读取头像内容");
        }
    }

    private String inspectAvatar(MultipartFile file) {
        try (ImageInputStream input = ImageIO.createImageInputStream(file.getInputStream())) {
            if (input == null) {
                throw new BusinessException(ErrorCode.BAD_REQUEST, "头像图片格式无效");
            }
            Iterator<ImageReader> readers = ImageIO.getImageReaders(input);
            if (!readers.hasNext()) {
                throw new BusinessException(ErrorCode.BAD_REQUEST, "头像图片格式无效");
            }
            ImageReader reader = readers.next();
            try {
                reader.setInput(input, true, true);
                int width = reader.getWidth(0);
                int height = reader.getHeight(0);
                long pixels = Math.multiplyExact((long) width, height);
                if (width <= 0 || height <= 0 || width > 10_000 || height > 10_000 || pixels > 40_000_000L) {
                    throw new BusinessException(ErrorCode.BAD_REQUEST, "头像图片尺寸超出限制");
                }
                return switch (reader.getFormatName().toLowerCase(Locale.ROOT)) {
                    case "jpeg", "jpg" -> "image/jpeg";
                    case "png" -> "image/png";
                    case "webp" -> "image/webp";
                    default -> throw new BusinessException(ErrorCode.BAD_REQUEST, "仅支持 JPG、PNG、WebP 格式");
                };
            } finally {
                reader.dispose();
            }
        } catch (BusinessException exception) {
            throw exception;
        } catch (Exception exception) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "头像图片检查失败");
        }
    }

    /**
     * 修改当前用户基础资料（显示昵称 / 邮箱）。
     *
     * <p>仅更新提供的字段；变更后失效资料缓存并广播 USER_PROFILE 同步
     * 事件，其他设备即时重拉。昵称与邮箱不出现在日志中。</p>
     *
     * @param userId 用户 ID
     * @param displayName 新显示昵称；null 表示不变
     * @param email 新邮箱；null 表示不变，空串表示清除
     * @return 更新后的用户资料
     */
    @Transactional(rollbackFor = Exception.class)
    public AuthUserDto updateProfile(UUID userId, String displayName, String email) {
        return updateProfile(userId, displayName, email, true);
    }

    /**
     * 管理端修改用户基础资料。操作者权限由管理服务校验；停用账号仍可由管理员修正资料。
     */
    @Transactional(rollbackFor = Exception.class)
    public AuthUserDto updateProfileByAdmin(UUID userId, String displayName, String email) {
        return updateProfile(userId, displayName, email, false);
    }

    private AuthUserDto updateProfile(UUID userId, String displayName, String email, boolean requireActive) {
        AuthUser user = authUserRepository.findById(userId)
                .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
        if (requireActive && !UserStatus.ACTIVE.getValue().equals(user.getStatus())) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不可用");
        }
        String nextDisplayName = displayName == null ? null : normalizeDisplayName(displayName);
        String nextEmail = email == null ? null : normalizeEmail(email);

        List<String> changedFields = new ArrayList<>(2);
        if (nextDisplayName != null && !nextDisplayName.equals(user.getDisplayName())) {
            user.setDisplayName(nextDisplayName);
            changedFields.add("displayName");
        }
        if (nextEmail != null && !nextEmail.equals(user.getEmail() == null ? "" : user.getEmail())) {
            user.setEmail(nextEmail.isEmpty() ? null : nextEmail);
            changedFields.add("email");
        }
        if (changedFields.isEmpty()) {
            return authUserRepository.findWithRolesAndPermissionsById(userId)
                    .map(this::toDto)
                    .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "用户不存在"));
        }
        authUserRepository.save(user);
        // 提交后再淘汰，避免提交窗口内被并发读回填旧资料。
        evictProfileCacheAfterCommit(userId);
        log.info("用户资料已更新: userId={}, fields={}", userId, changedFields);
        syncEventRecorder.record(new SyncEventCommand(
                userId,
                SyncScope.PREFERENCES,
                "USER_PROFILE",
                "USER_PROFILE",
                SyncAction.UPDATED,
                null,
                Map.of()
        ));
        return authUserRepository.findWithRolesAndPermissionsById(userId)
                .map(this::toDto)
                .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "当前用户不存在"));
    }

    private String normalizeDisplayName(String displayName) {
        String trimmed = displayName.trim();
        if (trimmed.isEmpty() || trimmed.length() > 120) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "显示昵称长度须为 1-120 个字符");
        }
        return trimmed;
    }

    private String normalizeEmail(String email) {
        String trimmed = email.trim();
        if (trimmed.isEmpty()) {
            return trimmed;
        }
        if (trimmed.length() > 255 || !trimmed.matches("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "邮箱格式不正确");
        }
        return trimmed.toLowerCase(Locale.ROOT);
    }

    /**
     * 撤销指定会话（主动登出其他设备）。
     *
     * <p>只做无锁状态判断，撤销本身走独立事务：在持锁事务里开独立事务更新同一行
     * 会形成跨连接自死锁。</p>
     *
     * @param userId 当前用户 ID
     * @param sessionId 会话 ID
     */
    public void revokeSession(UUID userId, UUID sessionId) {
        AuthActiveSession session = activeSessionRepository.findSessionSnapshot(sessionId, userId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "会话不存在"));
        if (session.isRevoked()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "会话已被撤销");
        }
        sessionRevocationService.revokeSessionAndDeactivate(
                userId, sessionId, "用户主动撤销", Duration.ofDays(30));
    }

    private AuthUserDto toDto(AuthUser profile) {
        String avatarUrl = AuthUserMapper.resolveAvatarUrl(profile, userAvatarAssets);
        return AuthUserMapper.toDto(profile, avatarUrl);
    }
}
