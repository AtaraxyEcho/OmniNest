package com.omninest.modules.user.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.Permissions;
import com.omninest.common.security.Roles;
import com.omninest.modules.user.domain.AuthUser;
import com.omninest.modules.user.domain.UserStatus;
import com.omninest.modules.user.repository.AuthUserRepository;
import com.omninest.modules.user.util.AuthUserMapper;
import java.util.Comparator;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * 管理台操作者边界：以数据库当前状态复核操作者权限，并约束其可授予的权限范围。
 *
 * <p>访问令牌里的 roles/permissions 声明签发后不再更新，管理台写操作必须以
 * {@code auth_users}/{@code auth_roles} 的当前绑定为准，否则被降权的用户在其令牌
 * 有效期内仍能继续改角色。</p>
 *
 * @author OmniNest
 */
@Component
@RequiredArgsConstructor
public class AdminActorGuard {

    /** 仅包含写/管理类权限：只读权限（system:user:read / system:config:read）不得通过写侧操作者校验。 */
    private static final Set<String> ADMIN_MANAGE_PERMISSIONS = Set.of(
            Permissions.SYSTEM_USER_MANAGE,
            Permissions.SYSTEM_CONFIG_MANAGE,
            Permissions.TASK_ADMIN,
            Permissions.PHOTO_ADMIN,
            Permissions.MEDIA_LIBRARY_MANAGE
    );

    private final AuthUserRepository authUserRepository;

    /**
     * 读取操作者当前角色与权限，校验其仍具备管理台身份或管理类权限。
     *
     * @param actorUserId 操作者用户标识
     * @return 已加载角色与权限的用户实体
     */
    public AuthUser requireFreshAdminActor(UUID actorUserId) {
        AuthUser actor = requireActiveActor(actorUserId);
        Set<String> roleCodes = AuthUserMapper.roleCodes(actor);
        if (roleCodes.contains(Roles.SUPER_ADMIN) || roleCodes.contains(Roles.ADMIN)) {
            return actor;
        }
        Set<String> permissionCodes = AuthUserMapper.permissionCodes(actor);
        boolean hasAdminPermission = permissionCodes.stream().anyMatch(ADMIN_MANAGE_PERMISSIONS::contains);
        if (!hasAdminPermission) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "操作者已失去管理权限");
        }
        return actor;
    }

    /**
     * 读取操作者当前角色与权限，校验其具备指定管理权限（超级管理员直接放行）。
     *
     * @param actorUserId 操作者用户标识
     * @param requiredPermission 所需权限编码
     * @return 已加载角色与权限的用户实体
     */
    public AuthUser requireFreshAdminActor(UUID actorUserId, String requiredPermission) {
        AuthUser actor = requireActiveActor(actorUserId);
        Set<String> roleCodes = AuthUserMapper.roleCodes(actor);
        if (roleCodes.contains(Roles.SUPER_ADMIN)) {
            return actor;
        }
        if (requiredPermission == null || requiredPermission.isBlank()) {
            return requireFreshAdminActor(actorUserId);
        }
        if (!AuthUserMapper.permissionCodes(actor).contains(requiredPermission)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "操作者已失去管理权限");
        }
        return actor;
    }

    private AuthUser requireActiveActor(UUID actorUserId) {
        AuthUser actor = authUserRepository.findWithRolesAndPermissionsById(actorUserId)
                .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED, "操作者不存在"));
        if (!UserStatus.ACTIVE.getValue().equals(actor.getStatus())) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "操作者不可用");
        }
        return actor;
    }

    /**
     * 判断操作者是否为超级管理员。
     *
     * @param actor 已由 {@link #requireFreshAdminActor(UUID)} 加载的操作者
     * @return 是否超级管理员
     */
    public boolean isSuperAdmin(AuthUser actor) {
        return AuthUserMapper.roleCodes(actor).contains(Roles.SUPER_ADMIN);
    }

    /**
     * 实时复核操作者当前是否为有效超级管理员。
     *
     * @param actorUserId 操作者用户标识
     * @return 已加载角色与权限的超级管理员实体
     */
    public AuthUser requireFreshSuperAdmin(UUID actorUserId) {
        AuthUser actor = requireActiveActor(actorUserId);
        if (!isSuperAdmin(actor)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "仅超级管理员可执行此操作");
        }
        return actor;
    }

    /**
     * 校验对管理员账户的敏感操作只能由超级管理员发起。
     *
     * <p>普通管理员之间互为同级，改状态、重置验证器或强制吊销会话都足以把对方挡在门外，
     * 因此这类操作必须更高层级把关；操作自己的账户不受约束。</p>
     *
     * @param actor 已由 {@link #requireFreshAdminActor(UUID)} 加载的操作者
     * @param target 目标用户
     * @param action 操作描述，用于错误文案
     */
    public void requireSuperAdminForAdminTarget(AuthUser actor, AuthUser target, String action) {
        if (actor.getId().equals(target.getId())) {
            return;
        }
        if (isSuperAdmin(actor)) {
            return;
        }
        Set<String> targetRoles = AuthUserMapper.roleCodes(target);
        if (targetRoles.contains(Roles.ADMIN) || targetRoles.contains(Roles.SUPER_ADMIN)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "仅超级管理员可" + action);
        }
        // 自定义高权角色账户同样受保护：禁止低权子管理员借改密/解绑 2FA 接管拥有管理权限或超己权限范围的账号。
        Set<String> targetPermissions = AuthUserMapper.permissionCodes(target);
        if (!targetPermissions.isEmpty()) {
            boolean hasAdminPermission = targetPermissions.stream().anyMatch(ADMIN_MANAGE_PERMISSIONS::contains);
            Set<String> actorPermissions = AuthUserMapper.permissionCodes(actor);
            if (hasAdminPermission || !actorPermissions.containsAll(targetPermissions)) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "仅超级管理员可" + action);
            }
        }
    }

    /**
     * 校验操作者有权修改目标用户的存储配额。
     *
     * <p>配额是自我提权最近的一条路：普通管理员把自己或同级管理员的配额改成无限制
     * （{@code quota_bytes <= 0}）即等于摆脱容量约束。因此改自己的配额一律拒绝，
     * 无限制与针对管理员账户的改动只允许超级管理员发起。</p>
     *
     * @param actorUserId 操作者用户标识
     * @param targetUserId 目标用户标识
     * @param unlimitedRequested 是否把配额设为无限制
     */
    public void requireQuotaMutationAuthority(
            UUID actorUserId,
            UUID targetUserId,
            boolean unlimitedRequested
    ) {
        if (actorUserId == null || targetUserId == null) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "配额操作缺少有效主体");
        }
        if (actorUserId.equals(targetUserId)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "不能修改自己的存储配额");
        }
        AuthUser actor = requireFreshAdminActor(actorUserId, Permissions.SYSTEM_USER_MANAGE);
        if (isSuperAdmin(actor)) {
            return;
        }
        if (unlimitedRequested) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "仅超级管理员可将存储配额设为无限制");
        }
        authUserRepository.findWithRolesAndPermissionsById(targetUserId)
                .ifPresent(target -> requireSuperAdminForAdminTarget(actor, target, "调整管理员的存储配额"));
    }

    /**
     * 校验非超级管理员不得授予或配置包含管理特权的权限集合，避免通过自定义角色绕过管理员委派边界。
     *
     * @param actor 已由 {@link #requireFreshAdminActor(UUID)} 加载的操作者
     * @param requestedCodes 待授予或配置的权限编码集合
     * @param action 操作描述，用于错误文案
     */
    public void requireNoAdminManagePermissions(AuthUser actor, Set<String> requestedCodes, String action) {
        if (isSuperAdmin(actor) || requestedCodes == null || requestedCodes.isEmpty()) {
            return;
        }
        boolean containsAdminPermission = requestedCodes.stream().anyMatch(ADMIN_MANAGE_PERMISSIONS::contains);
        if (containsAdminPermission) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "仅超级管理员可" + action);
        }
    }

    /**
     * 校验待授予的权限编码是操作者自身权限集合的子集，阻止自助提权。
     *
     * <p>角色权限只影响绑定到该角色的用户，操作者将自己角色的权限放大等同于给自己授权，
     * 因此授予范围不得超过其当前生效的权限；超级管理员持有权限全集，不受该约束。</p>
     *
     * @param actor 已由 {@link #requireFreshAdminActor(UUID)} 加载的操作者
     * @param requestedCodes 待授予的权限编码集合
     */
    public void requireGrantWithinActorScope(AuthUser actor, Set<String> requestedCodes) {
        if (requestedCodes.isEmpty()) {
            return;
        }
        Set<String> actorCodes = AuthUserMapper.permissionCodes(actor);
        List<String> exceeded = requestedCodes.stream()
                .filter(code -> !actorCodes.contains(code))
                .sorted(Comparator.naturalOrder())
                .toList();
        if (!exceeded.isEmpty()) {
            throw new BusinessException(ErrorCode.FORBIDDEN,
                    "不能授予操作者自身不具备的权限：" + String.join(", ", exceeded));
        }
    }
}
